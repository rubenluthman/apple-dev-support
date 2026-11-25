import AppleTestSupport
import Testing

@Suite("SpeedRun")
struct SpeedRunTests {
    @Test("is disabled unless the named variable is 1")
    func enabledOnlyWithFlag() {
        #expect(SpeedRun(flag: "X", environment: [:]).isEnabled == false)
        #expect(SpeedRun(flag: "X", environment: ["X": "0"]).isEnabled == false)
        #expect(SpeedRun(flag: "X", environment: ["Y": "1"]).isEnabled == false)
        #expect(SpeedRun(flag: "X", environment: ["X": "1"]).isEnabled)
    }

    @Test("expect is a no-op without the flag: a false condition and its message are never evaluated")
    func expectIsNoOpWithoutFlag() {
        let run = SpeedRun(flag: "X", environment: [:])
        var evaluated = false
        run.expect({ evaluated = true; return false }(), { evaluated = true; return "never" }())
        #expect(evaluated == false)
    }

    @Test("expect records an issue with the flag on and a false condition")
    func expectFailsWithFlag() {
        let run = SpeedRun(flag: "X", environment: ["X": "1"])
        withKnownIssue { run.expect(false, "too slow") }
        withKnownIssue { run.expect(false) }
        run.expect(true)
    }
}

@Suite("Timing statistics")
struct TimingStatisticsTests {
    @Test("median of an odd count is the middle sample, whatever the order")
    func medianOdd() {
        #expect([5.0, 1.0, 3.0].median == 3.0)
        #expect([7.0].median == 7.0)
    }

    @Test("median of an even count is the upper middle sample")
    func medianEven() {
        #expect([4.0, 1.0, 3.0, 2.0].median == 3.0)
    }

    @Test("p95 picks the sample at index count * 0.95, capped at the last")
    func p95Index() {
        let hundred = (1...100).map(Double.init)
        #expect(hundred.shuffled().p95 == 96.0)
        #expect([2.0, 1.0].p95 == 2.0)
        #expect([9.0].p95 == 9.0)
        #expect(Array(1...20).map(Double.init).p95 == 20.0)
    }

    @Test("both are nil for an empty list, so a run that measured nothing cannot pass a budget")
    func emptyIsNil() {
        #expect([Double]().median == nil)
        #expect([Double]().p95 == nil)
    }

    @Test("they accept any sequence of Double, and do not mutate the source")
    func anySequence() {
        let samples = [3.0, 1.0, 2.0]
        #expect(samples.lazy.map { $0 * 2 }.median == 4.0)
        #expect(samples == [3.0, 1.0, 2.0])
    }
}
