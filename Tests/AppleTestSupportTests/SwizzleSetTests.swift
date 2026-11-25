import AppleTestSupport
import Foundation
import ObjectiveC
import Testing

@objc(ATSSwizzleTarget)
private final class SwizzleTarget: NSObject {
    @objc dynamic func number() -> Int { 1 }
}

@objc(ATSSwizzleBase)
private class SwizzleBase: NSObject {
    @objc dynamic func amount() -> Int { 1 }
}

@objc(ATSSwizzleDerived)
private final class SwizzleDerived: SwizzleBase {}

@objc(ATSSwizzleDerivedOverride)
private final class SwizzleDerivedOverride: SwizzleBase {
    @objc dynamic override func amount() -> Int { 5 }
}

@Suite("SwizzleSet", .serialized)
struct SwizzleSetTests {
    @Test("replace changes the method and uninstall restores it")
    func replaceAndRestore() {
        let set = SwizzleSet()
        let target = SwizzleTarget()
        let block: @convention(block) (AnyObject) -> Int = { _ in 2 }
        set.replace(SwizzleTarget.self, #selector(SwizzleTarget.number), with: block)
        #expect(set.isInstalled)
        #expect(target.number() == 2)
        set.uninstall()
        #expect(!set.isInstalled)
        #expect(target.number() == 1)
    }

    @Test("uninstall restores in reverse order, so stacked replacements unwind to the original")
    func reverseOrder() {
        let set = SwizzleSet()
        let target = SwizzleTarget()
        let first: @convention(block) (AnyObject) -> Int = { _ in 2 }
        let second: @convention(block) (AnyObject) -> Int = { _ in 3 }
        set.replace(SwizzleTarget.self, #selector(SwizzleTarget.number), with: first)
        set.replace(SwizzleTarget.self, #selector(SwizzleTarget.number), with: second)
        #expect(target.number() == 3)
        set.uninstall()
        #expect(target.number() == 1)
    }

    @Test("a missing method is ignored")
    func missingMethod() {
        let set = SwizzleSet()
        let block: @convention(block) (AnyObject) -> Int = { _ in 2 }
        set.replace(SwizzleTarget.self, NSSelectorFromString("doesNotExist"), with: block)
        #expect(!set.isInstalled)
    }

    #if os(macOS)
    // Exit tests spawn a child process, which Swift Testing supports on macOS only.
    @Test("replacing an inherited method stops the process")
    func inheritedMethodStops() async {
        await #expect(processExitsWith: .failure) {
            let block: @convention(block) (AnyObject) -> Int = { _ in 2 }
            SwizzleSet().replace(SwizzleDerived.self, NSSelectorFromString("amount"), with: block)
        }
    }
    #endif

    @Test("an overriding subclass swizzles and restores while the superclass is untouched")
    func overridingSubclass() {
        let set = SwizzleSet()
        let base = SwizzleBase()
        let derived = SwizzleDerivedOverride()
        let block: @convention(block) (AnyObject) -> Int = { _ in 7 }
        set.replace(SwizzleDerivedOverride.self, #selector(SwizzleBase.amount), with: block)
        #expect(derived.amount() == 7)
        #expect(base.amount() == 1)
        set.uninstall()
        #expect(derived.amount() == 5)
        #expect(base.amount() == 1)
    }
}
