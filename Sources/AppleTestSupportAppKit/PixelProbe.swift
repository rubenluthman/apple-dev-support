import AppKit

/// Pixel checks that mean what they say in Light and Dark Mode.
///
/// Set the view's appearance first (`view.appearance = NSAppearance(named: .aqua)`), so the result does not
/// depend on the Mac's setting.
@MainActor
public enum PixelProbe {
    /// Counts pixels in `rect` that differ visibly from the background, taken from the rect's bottom-right pixel.
    ///
    /// Alpha counts as well as color, so black ink on a clear background is ink.
    /// A blank canvas counts 0 in either appearance; counting "not white" counted a blank dark canvas as all ink.
    /// Returns `nil` when the view cannot be rendered.
    public static func inkPixelCount(in view: NSView, rect: NSRect) -> Int? {
        guard let rep = view.bitmapImageRepForCachingDisplay(in: rect) else { return nil }
        view.cacheDisplay(in: rect, to: rep)
        guard let background = rep.colorAt(x: rep.pixelsWide - 1, y: rep.pixelsHigh - 1)?.usingColorSpace(.deviceRGB) else { return nil }
        var ink = 0
        for y in 0..<rep.pixelsHigh {
            for x in 0..<rep.pixelsWide {
                guard let c = rep.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) else { continue }
                let distance = abs(c.redComponent - background.redComponent) + abs(c.greenComponent - background.greenComponent) + abs(c.blueComponent - background.blueComponent) + abs(c.alphaComponent - background.alphaComponent)
                if distance > 0.15 { ink += 1 }
            }
        }
        return ink
    }
}
