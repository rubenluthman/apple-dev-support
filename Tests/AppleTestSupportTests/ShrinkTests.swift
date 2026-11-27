import AppleTestSupport
import Testing

@Suite("shrink")
struct ShrinkTests {
    @Test("finds the two steps that matter")
    func minimalPair() throws {
        let result = try shrink(Array(0..<100)) { $0.contains(3) && $0.contains(7) }
        #expect(result == [3, 7])
    }

    @Test("the result still fails and keeps the order, for a failure that depends on order")
    func keepsOrder() throws {
        let fails: ([Int]) -> Bool = { steps in
            guard let a = steps.firstIndex(of: 90), let b = steps.lastIndex(of: 5) else { return false }
            return a < b
        }
        let input = Array(0..<100) + Array(0..<10)
        let result = try shrink(input, stillFails: fails)
        #expect(fails(result))
        #expect(result == [90, 5])
    }

    @Test("no single step can be removed from the result")
    func oneMinimal() throws {
        let fails: ([Int]) -> Bool = { $0.filter { $0 % 10 == 0 }.count >= 3 }
        let result = try shrink(Array(0..<57), stillFails: fails)
        #expect(fails(result))
        for i in result.indices {
            var smaller = result
            smaller.remove(at: i)
            #expect(!fails(smaller))
        }
    }

    @Test("a sequence that does not fail throws ShrinkInputDoesNotFail")
    func rejectsPassingInput() {
        #expect(throws: ShrinkInputDoesNotFail.self) {
            try shrink([1, 2, 3]) { _ in false }
        }
    }

    @Test("an error from the check propagates")
    func propagatesError() {
        struct Boom: Error {}
        #expect(throws: Boom.self) { try shrink([1]) { _ in throw Boom() } }
    }
}
