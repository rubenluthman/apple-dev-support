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
