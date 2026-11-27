import AppleTestSupport
import Testing

@Suite("SplitMix64 and TestSeed")
struct SplitMix64Tests {
    @Test("matches the reference outputs for two seeds")
    func pinnedOutputs() {
        var zero = SplitMix64(seed: 0)
        #expect((0..<4).map { _ in zero.next() } == [
            0xe220a8397b1dcdaf, 0x6e789e6aa1b965f4, 0x06c45d188009454f, 0xf88bb8a8724c81ec,
        ])
        var other = SplitMix64(seed: 12345)
        #expect((0..<4).map { _ in other.next() } == [
            0x22118258a9d111a0, 0x346edce5f713f8ed, 0x1e9a57bc80e6721d, 0x2d160e7e5c3f42ca,
        ])
    }

    @Test("the same seed repeats and a different seed differs")
    func determinism() {
        var a = SplitMix64(seed: 7), b = SplitMix64(seed: 7), c = SplitMix64(seed: 8)
        #expect(a.next() == b.next())
        #expect(a.next() != c.next())
    }

    @Test("TestSeed names the seed and replays its sequence")
    func testSeed() {
        let seed = TestSeed(42, label: "editing")
        #expect(seed.description == "seed 42 (editing)")
        #expect(TestSeed(42).description == "seed 42")
        var fromSeed = seed.generator, direct = SplitMix64(seed: 42)
        #expect(fromSeed.next() == direct.next())
        #expect(String(describing: seed.comment) == "seed 42 (editing)")
    }
}
