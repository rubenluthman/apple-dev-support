import ObjectiveC

/// Replaces instance-method implementations and puts the originals back.
///
/// A probe installs for one test and calls ``uninstall()`` in a `defer`, so a later test never runs through a
/// stale wrapper: a leftover swizzle changes every later test in the process. Restoring writes the original
/// implementation onto the same class, which behaves as before even where the method was inherited.
/// Use it from one thread at a time, normally the main thread.
public final class SwizzleSet {
    private var undo: [() -> Void] = []

    public init() {}

    /// True while at least one replacement is installed.
    public var isInstalled: Bool { !undo.isEmpty }

    /// Replaces `selector` on `cls` with `block`, an `@convention(block)` closure whose first parameter is the
    /// receiver. Does nothing when the class has no such instance method.
    public func replace(_ cls: AnyClass, _ selector: Selector, with block: Any) {
        guard let method = class_getInstanceMethod(cls, selector) else { return }
        let original = method_getImplementation(method)
        let encoding = method_getTypeEncoding(method)
        class_replaceMethod(cls, selector, imp_implementationWithBlock(block), encoding)
        undo.append { class_replaceMethod(cls, selector, original, encoding) }
    }

    /// Restores every original implementation, last replacement first.
    public func uninstall() {
        for restore in undo.reversed() { restore() }
        undo = []
    }
}
