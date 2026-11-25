import Foundation
import Testing

/// Gates wall-clock assertions behind an environment flag.
///
/// Elapsed-time assertions only count in a separate speed run. In the commit run the same tests still execute
/// and keep every correctness assertion, but a busy machine cannot fail them on time.
public struct SpeedRun: Sendable {
    /// The environment variable that turns the speed run on, when set to `1`.
    public let flag: String

    /// True when the environment variable named by `flag` is `1`.
    public let isEnabled: Bool

    /// - Parameters:
    ///   - flag: The environment variable name, chosen by the project.
    ///   - environment: Where to read it; defaults to the process environment.
    public init(flag: String, environment: [String: String] = ProcessInfo.processInfo.environment) {
        self.flag = flag
        self.isEnabled = environment[flag] == "1"
    }

    /// Like `#expect`, but evaluated only in the speed run.
    ///
    /// A failure shows `condition()`, not the caller's expression, so pass a message that says what was expected.
    public func expect(
        _ condition: @autoclosure () -> Bool,
        _ message: @autoclosure () -> String? = nil,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        guard isEnabled else { return }
        #expect(condition(), message().map { Comment(rawValue: $0) }, sourceLocation: sourceLocation)
    }
}

/// Summary statistics for timing samples.
///
/// Both are `nil` for an empty sequence. A test that measured nothing must not pass a speed budget with a made-up
/// zero, so the caller unwraps with `try #require(samples.median)` and an empty run fails there.
extension Sequence<Double> {
    /// The middle sample. With an even count it is the upper of the two middle samples, not their mean, so the
    /// result is always a sample that was measured.
    public var median: Double? {
        let sorted = self.sorted()
        return sorted.isEmpty ? nil : sorted[sorted.count / 2]
    }

    /// The sample at index `Int(count * 0.95)`, capped at the last one. For 100 samples that is the 96th smallest.
    public var p95: Double? {
        let sorted = self.sorted()
        return sorted.isEmpty ? nil : sorted[Swift.min(sorted.count - 1, Int(Double(sorted.count) * 0.95))]
    }
}
