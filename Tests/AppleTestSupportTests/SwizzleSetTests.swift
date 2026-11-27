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

@objc(ATSSwizzleDerivedOverride)
private final class SwizzleDerivedOverride: SwizzleBase {
    @objc dynamic override func amount() -> Int { 5 }
}

// Each inherited-method test has its own classes, because an added copy outlives the test.
@objc(ATSInhBase1) private class InhBase1: NSObject { @objc dynamic func amount() -> Int { 10 } }
@objc(ATSInhSub1) private final class InhSub1: InhBase1 {}
@objc(ATSInhBase2) private class InhBase2: NSObject { @objc dynamic func amount() -> Int { 20 } }
@objc(ATSInhSub2) private final class InhSub2: InhBase2 {}
@objc(ATSInhBase3) private class InhBase3: NSObject { @objc dynamic func amount() -> Int { 30 } }
@objc(ATSInhSub3) private final class InhSub3: InhBase3 {}
@objc(ATSInhBase4) private class InhBase4: NSObject { @objc dynamic func amount() -> Int { 40 } }
@objc(ATSInhSub4) private final class InhSub4: InhBase4 {}
@objc(ATSInhBase5) private class InhBase5: NSObject { @objc dynamic func amount() -> Int { 50 } }
@objc(ATSInhSub5) private final class InhSub5: InhBase5 {}
@objc(ATSInhBase6) private class InhBase6: NSObject { @objc dynamic func amount() -> Int { 60 } }
@objc(ATSInhSub6) private final class InhSub6: InhBase6 {}

private typealias IntBlock = @convention(block) (AnyObject) -> Int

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

    private static let amount = #selector(SwizzleBase.amount)

    @Test("replacing an inherited method works and uninstall returns the superclass's value")
    func inheritedReplaceAndRestore() {
        let set = SwizzleSet()
        let block: IntBlock = { _ in 99 }
        set.replace(InhSub1.self, Self.amount, with: block)
        #expect(InhSub1().amount() == 99)
        #expect(InhBase1().amount() == 10)
        set.uninstall()
        #expect(InhSub1().amount() == 10)
    }

    @Test("one set wrapping the superclass and then the inherited subclass method unwinds to the originals")
    func oneSetBothLevels() {
        let set = SwizzleSet()
        let a: IntBlock = { _ in 91 }
        let b: IntBlock = { _ in 92 }
        set.replace(InhBase2.self, Self.amount, with: a)
        set.replace(InhSub2.self, Self.amount, with: b)
        #expect(InhSub2().amount() == 92)
        set.uninstall()
        #expect(InhBase2().amount() == 20)
        #expect(InhSub2().amount() == 20)
    }

    @Test("two sets uninstalled inner first leave the subclass on the original")
    func twoSetsInnerFirst() {
        let a = SwizzleSet()
        let b = SwizzleSet()
        let blockA: IntBlock = { _ in 91 }
        let blockB: IntBlock = { _ in 92 }
        a.replace(InhBase3.self, Self.amount, with: blockA)
        b.replace(InhSub3.self, Self.amount, with: blockB)
        b.uninstall()
        #expect(InhSub3().amount() == 91)
        a.uninstall()
        #expect(InhBase3().amount() == 30)
        #expect(InhSub3().amount() == 30)
    }

    @Test("two sets uninstalled outer first leave the subclass on the original")
    func twoSetsOuterFirst() {
        let a = SwizzleSet()
        let b = SwizzleSet()
        let blockA: IntBlock = { _ in 91 }
        let blockB: IntBlock = { _ in 92 }
        a.replace(InhBase4.self, Self.amount, with: blockA)
        b.replace(InhSub4.self, Self.amount, with: blockB)
        a.uninstall()
        b.uninstall()
        #expect(InhBase4().amount() == 40)
        #expect(InhSub4().amount() == 40)
    }

    @Test("a copy left behind follows a later wrapper on the superclass and then the original")
    func copyFollowsSuperclass() {
        let first = SwizzleSet()
        let block: IntBlock = { _ in 99 }
        first.replace(InhSub5.self, Self.amount, with: block)
        first.uninstall()
        let second = SwizzleSet()
        let wrap: IntBlock = { _ in 77 }
        second.replace(InhBase5.self, Self.amount, with: wrap)
        #expect(InhSub5().amount() == 77)
        second.uninstall()
        #expect(InhSub5().amount() == 50)
    }

    @Test("a live wrapper on a copy survives another set's replace and uninstall on the superclass")
    func liveWrapperSurvives() {
        let inner = SwizzleSet()
        let innerBlock: IntBlock = { _ in 92 }
        inner.replace(InhSub6.self, Self.amount, with: innerBlock)
        let other = SwizzleSet()
        let otherBlock: IntBlock = { _ in 91 }
        other.replace(InhBase6.self, Self.amount, with: otherBlock)
        #expect(InhSub6().amount() == 92)
        other.uninstall()
        #expect(InhSub6().amount() == 92)
        inner.uninstall()
        #expect(InhSub6().amount() == 60)
    }
}
