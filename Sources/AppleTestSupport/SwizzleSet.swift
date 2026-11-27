import Foundation
import ObjectiveC

/// Replaces instance-method implementations and puts the originals back.
///
/// A probe installs for one test and calls ``uninstall()`` in a `defer`, so a later test never runs through a
/// stale wrapper: a leftover swizzle changes every later test in the process.
///
/// You can replace a method the class only inherits. Replacing it adds a copy to the subclass, and the
/// Objective-C runtime cannot remove an added method, so the copy stays on the subclass for the rest of the
/// process. While no replacement wraps it, the copy mirrors the superclass's current implementation, so the
/// subclass behaves as if it still inherited. The package keeps one process-wide table of these copies and
/// re-points every unwrapped copy after each ``replace(_:_:with:)`` and ``uninstall()``.
///
/// Limits:
/// - A swizzle made on the superclass outside `SwizzleSet` does not reach a subclass that has a copy.
/// - While two probes are stacked on one method, the inner one calls the implementation it captured at install.
///
/// Use it from one thread at a time, normally the main thread.
public final class SwizzleSet {
    private var undo: [() -> Void] = []

    public init() {}

    /// True while at least one replacement is installed.
    public var isInstalled: Bool { !undo.isEmpty }

    /// Replaces `selector` on `cls` with `block`, an `@convention(block)` closure whose first parameter is the
    /// receiver. Does nothing when the class has no such instance method. When `cls` only inherits the method,
    /// the replacement goes on a copy added to `cls`; see the type's documentation.
    public func replace(_ cls: AnyClass, _ selector: Selector, with block: Any) {
        guard let method = class_getInstanceMethod(cls, selector) else { return }
        let original = method_getImplementation(method)
        let encoding = method_getTypeEncoding(method)
        let key = CopyKey(cls, selector)
        CopyTable.lock.lock()
        if CopyTable.copies[key] == nil, !Self.defines(cls, selector) {
            CopyTable.copies[key] = CopyEntry(cls: cls, selector: selector, live: 0)
        }
        CopyTable.copies[key]?.live += 1
        class_replaceMethod(cls, selector, imp_implementationWithBlock(block), encoding)
        CopyTable.resync()
        CopyTable.lock.unlock()
        undo.append {
            CopyTable.lock.lock()
            class_replaceMethod(cls, selector, original, encoding)
            CopyTable.copies[key]?.live -= 1
            CopyTable.resync()
            CopyTable.lock.unlock()
        }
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

private struct CopyKey: Hashable {
    let cls: ObjectIdentifier
    let selector: String
    init(_ cls: AnyClass, _ selector: Selector) {
        self.cls = ObjectIdentifier(cls)
        self.selector = NSStringFromSelector(selector)
    }
}

private struct CopyEntry {
    let cls: AnyClass
    let selector: Selector
    /// Replacements installed on this copy, across all sets.
    var live: Int
}

/// Process-wide record of methods `SwizzleSet` added to subclasses, guarded by `lock`.
private enum CopyTable {
    static let lock = NSLock()
    nonisolated(unsafe) static var copies: [CopyKey: CopyEntry] = [:]

    /// Points every copy that no replacement wraps at its superclass's current implementation. Ancestors go
    /// first, so a chain of copies resolves. Call with `lock` held.
    static func resync() {
        let ordered = copies.values.filter { $0.live == 0 }.sorted { depth($0.cls) < depth($1.cls) }
        for entry in ordered {
            guard let superclass = class_getSuperclass(entry.cls),
                let parent = class_getInstanceMethod(superclass, entry.selector),
                let own = class_getInstanceMethod(entry.cls, entry.selector)
            else { continue }
            class_replaceMethod(
                entry.cls, entry.selector, method_getImplementation(parent), method_getTypeEncoding(own))
        }
    }

    private static func depth(_ cls: AnyClass) -> Int {
        var n = 0
        var current: AnyClass? = class_getSuperclass(cls)
        while let c = current { n += 1; current = class_getSuperclass(c) }
        return n
    }
}
