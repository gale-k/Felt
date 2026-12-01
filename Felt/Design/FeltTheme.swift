import SwiftUI

#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// The adaptive palette keeps text contrast and soft tinted surfaces independent.
enum FeltTheme {
    static let canvas = adaptive(light: 0xF8F6F1, dark: 0x1B1920)
    static let surface = adaptive(light: 0xFFFDF9, dark: 0x242129)
    static let ink = adaptive(light: 0x282331, dark: 0xF3ECF5)
    static let mutedInk = adaptive(light: 0x625D68, dark: 0xBFB4C5)
    static let rule = adaptive(light: 0xE7E0E8, dark: 0x3B3441)
    static let identity = adaptive(light: 0x674D79, dark: 0xD6BFE8)
    static let lately = adaptive(light: 0x40695A, dark: 0xA9CBB8)
    static let trace = adaptive(light: 0x445F82, dark: 0xB1C5E4)
    static let grow = adaptive(light: 0x775B31, dark: 0xDEC397)
    static let identityWash = adaptive(light: 0xEDE5F2, dark: 0x362A43)
    static let latelyWash = adaptive(light: 0xE7EEE8, dark: 0x273831)
    static let traceWash = adaptive(light: 0xE7EBF3, dark: 0x2D3545)
    static let growWash = adaptive(light: 0xF2EADA, dark: 0x3B3227)
    static let logFill = Color(red: 0.35, green: 0.24, blue: 0.43)

    static func color(_ hex: String) -> Color {
        guard let rgb = trackingRGB(hex) else { return identity }
        return Color(red: channel(rgb, shift: 16), green: channel(rgb, shift: 8), blue: channel(rgb, shift: 0))
    }

    static func trackingInk(_ hex: String, onDark: Bool) -> Color {
        let rgb = trackingRGB(hex) ?? 0xA18AB6
        let base = onDark ? 0.67 : 0.10
        let weight = onDark ? 0.33 : 0.40
        return Color(red: base + channel(rgb, shift: 16) * weight,
                     green: base + channel(rgb, shift: 8) * weight,
                     blue: base + channel(rgb, shift: 0) * weight)
    }

    private static func trackingRGB(_ hex: String) -> UInt32? {
        let digits = hex.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        return digits.count == 6 ? UInt32(digits, radix: 16) : nil
    }

    private static func channel(_ color: UInt32, shift: Int) -> Double {
        Double((color >> shift) & 0xFF) / 255
    }

    private static func adaptive(light: UInt32, dark: UInt32) -> Color {
        #if os(macOS)
        return Color(nsColor: NSColor(name: nil) { appearance in
            let rgb = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: channel(rgb, shift: 16), green: channel(rgb, shift: 8), blue: channel(rgb, shift: 0), alpha: 1)
        })
        #else
        return Color(uiColor: UIColor { traits in
            let rgb = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: channel(rgb, shift: 16), green: channel(rgb, shift: 8), blue: channel(rgb, shift: 0), alpha: 1)
        })
        #endif
    }
}
