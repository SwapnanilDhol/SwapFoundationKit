#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
import Foundation

/// AppKit counterpart of the `UIColor` hex helpers, so shared model code can
/// round-trip hex colours identically on macOS.
public extension NSColor {

    // MARK: - Hex Initialization

    convenience init?(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        guard Scanner(string: hex).scanHexInt64(&int) else {
            return nil
        }

        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            return nil
        }

        self.init(
            srgbRed: CGFloat(r) / 255,
            green: CGFloat(g) / 255,
            blue: CGFloat(b) / 255,
            alpha: CGFloat(a) / 255
        )
    }

    // MARK: - Hex Output

    /// Matches `UIColor.hexString(includeAlpha:)`: components are truncated,
    /// not rounded. A colour that cannot be expressed in sRGB reads as black.
    func hexString(includeAlpha: Bool = false) -> String {
        guard let color = usingColorSpace(.sRGB) else {
            return includeAlpha ? "#000000FF" : "#000000"
        }
        if includeAlpha {
            return String(format: "#%02X%02X%02X%02X",
                Int(color.redComponent * 255), Int(color.greenComponent * 255),
                Int(color.blueComponent * 255), Int(color.alphaComponent * 255))
        }
        return String(format: "#%02X%02X%02X",
            Int(color.redComponent * 255), Int(color.greenComponent * 255), Int(color.blueComponent * 255))
    }

    var hex: String { hexString() }
}
#endif
