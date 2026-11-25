import Foundation
import ObjectiveC

/// Replaces instance-method implementations and puts the originals back.
///
/// A probe installs for one test and calls ``uninstall()`` in a `defer`, so a later test never runs through a
/// stale wrapper: a leftover swizzle changes every later test in the process. Replace a method on the class
/// that defines it. Replacing an inherited method would add a copy to the subclass, and the Objective-C runtime
/// cannot remove an added method, so ``replace(_:_:with:)`` stops the process instead.
/// Use it from one thread at a time, normally the main thread.
public final class SwizzleSet {
    private var undo: [() -> Void] = []

    public init() {}

    /// True while at least one replacement is installed.
    public var isInstalled: Bool { !undo.isEmpty }

    /// Replaces `selector` on `cls` with `block`, an `@convention(block)` closure whose first parameter is the
    /// receiver. Does nothing when the class has no such instance method. Stops the process when `cls` only
    /// inherits the method: replace it on the class that defines it.
    public func replace(_ cls: AnyClass, _ selector: Selector, with block: Any) {
        guard let method = class_getInstanceMethod(cls, selector) else { return }
        if !Self.defines(cls, selector) {
            var owner: AnyClass? = class_getSuperclass(cls)
            while let candidate = owner, !Self.defines(candidate, selector) { owner = class_getSuperclass(candidate) }
            preconditionFailure(
                "SwizzleSet cannot replace \(selector) on \(cls): it is inherited from "
                    + "\(owner.map { String(describing: $0) } ?? "a superclass"). Replace it on that class; "
                    + "the runtime cannot remove a method added to a subclass, so it would outlive uninstall().")
        }
        let original = method_getImplementation(method)
        let encoding = method_getTypeEncoding(method)
        class_replaceMethod(cls, selector, imp_implementationWithBlock(block), encoding)
        undo.append { class_replaceMethod(cls, selector, original, encoding) }
    }

    private static func defines(_ cls: AnyClass, _ selector: Selector) -> Bool {
        var count: UInt32 = 0
        guard let list = class_copyMethodList(cls, &count) else { return false }
        defer { free(list) }
        return (0..<Int(count)).contains { method_getName(list[$0]) == selector }
    }

    /// Restores every original implementation, last replacement first.
    public func uninstall() {
        for restore in undo.reversed() { restore() }
        undo = []
    }
}
