import Testing

/// A seed that names itself in every failure message, so a failure can be reproduced from the log alone.
///
/// Pass `seed.comment` to `#expect`, `#require` or `Issue.record`. The failure then reads
/// `seed 42 (editing)`, and `TestSeed(42, label: "editing")` replays it.
public struct TestSeed: Sendable, CustomStringConvertible {
    public let value: UInt64
    public let label: String?

    public init(_ value: UInt64, label: String? = nil) {
        self.value = value
        self.label = label
    }

    /// A fresh generator at the start of this seed's sequence.
    public var generator: SplitMix64 { SplitMix64(seed: value) }

    public var description: String {
        label.map { "seed \(value) (\($0))" } ?? "seed \(value)"
    }

    /// The failure message to pass to `#expect`, `#require` or `Issue.record`.
    public var comment: Comment { Comment(rawValue: description) }
}
