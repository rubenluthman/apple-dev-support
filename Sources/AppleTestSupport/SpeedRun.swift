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
