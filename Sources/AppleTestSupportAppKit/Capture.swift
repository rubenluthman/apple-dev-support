import AppKit
import AppleTestSupport
import Testing

/// Why ``Capture`` refused to return a frame. A test that throws it fails with this message.
public enum CaptureFailure: Error, CustomStringConvertible, Equatable {
    /// The run loop did not complete a display pass in time (no window server, or the main thread is stuck).
    case noDisplayPass(seconds: TimeInterval)
    /// Every frame was one color: nothing was drawn, or only the background.
    case blank(width: Int, height: Int, seconds: TimeInterval)
    /// Two captures in a row never matched: the view keeps changing (an animation, a caret, a redraw loop).
    case unstable(attempts: Int, seconds: TimeInterval)
    /// The view could not take the asked-for appearance.
    case wrongLook(asked: String, got: String)
    /// The view cannot be rendered (zero size, or no bitmap).
    case notRendered

    public var description: String {
        switch self {
        case .noDisplayPass(let s):
            "capture: the run loop completed no display pass within \(s) s, so the view cannot be known to be drawn"
        case .blank(let w, let h, let s):
            "capture: the \(w)x\(h) frame stayed one color for \(s) s: the view drew nothing, or only its background"
        case .unstable(let n, let s):
            "capture: \(n) pairs of captures in \(s) s never matched: the view keeps changing"
        case .wrongLook(let asked, let got):
            "capture: asked for the \(asked) appearance but the view resolves to \(got)"
        case .notRendered:
            "capture: the view or rect has no size, or AppKit returned no bitmap"
        }
    }
}

/// The one way a test captures a view: a frame that is proven drawn, still and in the asked-for look.
///
/// ``frame(of:rect:appearance:timeout:)`` lays the view out, waits for a real display pass (the run loop's
/// `.beforeWaiting` point, after AppKit's and Core Animation's own work), then captures twice in a row. It returns
/// only when the two captures match and the frame is not blank. Otherwise it throws a ``CaptureFailure`` once
/// `timeout` passes; it never waits longer.
///
/// Blank means: within the rect, no pixel differs from the background (the most common color) by more than
/// ``margin`` of 255 in any channel. That holds in Light and Dark, where a blank canvas is all ink by a
/// "not white" count.
@MainActor
public enum Capture {
    /// Per-channel distance, of 255, at or under which two pixels count as the same color.
    public nonisolated static let margin = 6

    /// A captured frame: tightly packed 8-bit RGBA bytes in sRGB, rows top to bottom.
    public struct Frame: Sendable {
        public let pixelsWide: Int
        public let pixelsHigh: Int
        public let bytes: [UInt8]
        /// The most common color of the frame, as RGBA.
        public let background: [UInt8]
        /// Pairs of captures taken before two matched; 1 means the first pair matched.
        public let attempts: Int

        /// Pixels that differ from ``background`` by more than ``Capture/margin``.
        public var inkPixelCount: Int {
            var ink = 0
            let bg = background
            bytes.withUnsafeBufferPointer { p in
                var i = 0
                while i < p.count {
                    if Capture.apart(p, i, bg) { ink += 1 }
                    i += 4
                }
            }
            return ink
        }

        /// The frame as PNG data.
        public func pngData() throws -> Data {
            var copy = bytes
            let image: CGImage? = copy.withUnsafeMutableBytes { raw in
                CGContext(data: raw.baseAddress, width: pixelsWide, height: pixelsHigh, bitsPerComponent: 8,
                          bytesPerRow: pixelsWide * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.makeImage()
            }
            guard let image,
                  let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
            else { throw CaptureFailure.notRendered }
            return png
        }

        /// Writes the frame as a PNG file.
        public func write(to url: URL) throws {
            try pngData().write(to: url)
        }

        /// Attaches the frame to the running test as a PNG.
        public func attach(named name: String, sourceLocation: SourceLocation = #_sourceLocation) throws {
            Attachment.record(try pngData(), named: name.hasSuffix(".png") ? name : name + ".png", sourceLocation: sourceLocation)
        }
    }

    /// Captures `rect` of `view` (default: its bounds) once it is drawn and still.
    ///
    /// - Parameters:
    ///   - appearance: when given, set on the view and checked; `nil` keeps the view's own.
    ///   - timeout: seconds for the whole call, display passes included.
    public static func frame(
        of view: NSView,
        rect: NSRect? = nil,
        appearance: NSAppearance.Name? = nil,
        timeout: TimeInterval = 10
    ) async throws -> Frame {
        if let appearance {
            view.appearance = NSAppearance(named: appearance)
            let got = view.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua])
            guard got == appearance else { throw CaptureFailure.wrongLook(asked: appearance.rawValue, got: got?.rawValue ?? "none") }
        }
        let rect = rect ?? view.bounds
        let deadline = ContinuousClock.now + .seconds(timeout)
        func remaining() -> TimeInterval { max(0, (deadline - ContinuousClock.now).seconds) }

        try await displayPass(of: view, timeout: remaining(), total: timeout)
        guard var previous = capture(view, rect) else { throw CaptureFailure.notRendered }
        var attempts = 0
        while true {
            attempts += 1
            try await displayPass(of: view, timeout: remaining(), total: timeout)
            guard let next = capture(view, rect) else { throw CaptureFailure.notRendered }
            let blank = isBlank(next)
            if !blank, !differs(previous, next) {
                return Frame(pixelsWide: next.w, pixelsHigh: next.h, bytes: next.bytes, background: next.background, attempts: attempts)
            }
            previous = next
            if remaining() <= 0 {
                throw blank
                    ? CaptureFailure.blank(width: next.w, height: next.h, seconds: timeout)
                    : CaptureFailure.unstable(attempts: attempts, seconds: timeout)
            }
        }
    }

    // MARK: - Display pass

    /// Lays out and draws what is invalidated, then waits until the run loop is about to sleep: after AppKit's and
    /// Core Animation's own `.beforeWaiting` work.
    private static func displayPass(of view: NSView, timeout: TimeInterval, total: TimeInterval) async throws {
        view.layoutSubtreeIfNeeded()
        view.window?.layoutIfNeeded()
        view.displayIfNeeded()
        view.window?.displayIfNeeded()
        let passed = PassCounter()
        let observer = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.beforeWaiting.rawValue, false, CFIndex.max) { _, _ in
            passed.count += 1
        }
        CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
        defer { CFRunLoopRemoveObserver(CFRunLoopGetMain(), observer, .commonModes) }
        guard await waitUntil(timeout: timeout, { passed.count > 0 }) else { throw CaptureFailure.noDisplayPass(seconds: total) }
    }

    /// Counts display passes. The observer runs on the main run loop and the reader on the main actor, the same thread.
    private final class PassCounter: @unchecked Sendable { var count = 0 }

    // MARK: - Pixels

    private struct Raw {
        var w: Int
        var h: Int
        var bytes: [UInt8]
        var background: [UInt8]
    }

    private static func capture(_ view: NSView, _ rect: NSRect) -> Raw? {
        guard rect.width >= 1, rect.height >= 1, let rep = view.bitmapImageRepForCachingDisplay(in: rect) else { return nil }
        view.cacheDisplay(in: rect, to: rep)
        guard let cg = rep.cgImage else { return nil }
        let w = cg.width, h = cg.height
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        let drawn: Bool = bytes.withUnsafeMutableBytes { raw in
            guard let ctx = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard drawn else { return nil }
        return Raw(w: w, h: h, bytes: bytes, background: mostCommon(bytes))
    }

    /// The most common RGBA value; runs of one color are counted at once, so a large flat frame is cheap.
    nonisolated private static func mostCommon(_ bytes: [UInt8]) -> [UInt8] {
        var counts: [UInt32: Int] = [:]
        bytes.withUnsafeBytes { raw in
            let pixels = raw.bindMemory(to: UInt32.self)
            guard pixels.count > 0 else { return }
            var run = pixels[0]
            var length = 0
            for p in pixels {
                if p == run { length += 1 } else {
                    counts[run, default: 0] += length
                    run = p
                    length = 1
                }
            }
            counts[run, default: 0] += length
        }
        let best = counts.max { $0.value < $1.value }?.key ?? 0
        return withUnsafeBytes(of: best) { Array($0) }
    }

    nonisolated fileprivate static func apart(_ p: UnsafeBufferPointer<UInt8>, _ i: Int, _ bg: [UInt8]) -> Bool {
        for c in 0..<4 where abs(Int(p[i + c]) - Int(bg[c])) > margin { return true }
        return false
    }

    nonisolated private static func isBlank(_ r: Raw) -> Bool {
        r.bytes.withUnsafeBufferPointer { p in
            var i = 0
            while i < p.count {
                if apart(p, i, r.background) { return false }
                i += 4
            }
            return true
        }
    }

    nonisolated private static func differs(_ a: Raw, _ b: Raw) -> Bool {
        if a.w != b.w || a.h != b.h { return true }
        return a.bytes.withUnsafeBufferPointer { pa in
            b.bytes.withUnsafeBufferPointer { pb in
                if memcmp(pa.baseAddress!, pb.baseAddress!, pa.count) == 0 { return false }
                for i in 0..<pa.count where abs(Int(pa[i]) - Int(pb[i])) > margin { return true }
                return false
            }
        }
    }
}

private extension Duration {
    var seconds: TimeInterval { Double(components.seconds) + Double(components.attoseconds) / 1e18 }
}
