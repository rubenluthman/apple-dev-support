/// Thrown by `shrink` when the steps it was given do not fail.
public struct ShrinkInputDoesNotFail: Error, Sendable {}

/// Shortens a failing list of steps to a smaller list that still fails.
///
/// It drops chunks first (halves, quarters, and so on), then single steps, and stops when removing any one
/// step makes the check pass. The remaining steps keep their order. It is delta debugging, and it knows
/// nothing about what a step is. The result is not always the shortest possible list, only one where no
/// single step can be removed.
///
/// - Parameters:
///   - steps: A list for which `stillFails` returns true.
///   - stillFails: Runs the steps and returns true when the failure shows up. A thrown error ends the shrink.
/// - Throws: `ShrinkInputDoesNotFail` when `stillFails(steps)` is false, or whatever `stillFails` throws.
public func shrink<Step>(
    _ steps: [Step],
    stillFails: ([Step]) throws -> Bool
) throws -> [Step] {
    guard try stillFails(steps) else { throw ShrinkInputDoesNotFail() }
    var current = steps
    var chunk = max(current.count / 2, 1)
    while true {
        var removedAny = false
        var start = 0
        while start < current.count {
            var candidate = current
            candidate.removeSubrange(start..<min(start + chunk, current.count))
            if try stillFails(candidate) {
                current = candidate
                removedAny = true
            } else {
                start += chunk
            }
        }
        if chunk > 1 {
            chunk = max(chunk / 2, 1)
        } else if !removedAny {
            return current
        }
    }
}
