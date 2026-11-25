import AppleTestSupport
import Foundation
import ObjectiveC
import Testing

@objc(ATSSwizzleTarget)
private final class SwizzleTarget: NSObject {
    @objc dynamic func number() -> Int { 1 }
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
}
