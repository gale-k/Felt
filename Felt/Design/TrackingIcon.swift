import ImageIO
import SwiftUI
import UniformTypeIdentifiers

#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// Symbols, emoji and small imported images share the existing icon string, so
/// finished entries can keep their icon snapshots without relying on asset paths.
struct TrackingIcon: View {
    let value: String
    var fallback: String = "circle"

    var body: some View {
        Group {
            if let data = Self.thumbnailData(value), let image = Self.nativeImage(data) {
                image.resizable().scaledToFit()
            } else if Self.isEmoji(value) {
                Text(value).lineLimit(1)
            } else if let symbol = FeltTrackingSymbol(rawValue: value) {
                FeltTrackingGlyph(symbol: symbol)
            } else if Self.hasSymbol(value) {
                Image(systemName: value).symbolRenderingMode(.monochrome)
            } else if let symbol = FeltTrackingSymbol(rawValue: fallback) {
                // A group can supply a Felt symbol to items that use its default icon.
                FeltTrackingGlyph(symbol: symbol)
            } else {
                Image(systemName: fallback).symbolRenderingMode(.monochrome)
            }
        }
        .accessibilityHidden(true)
    }

    private static let imagePrefix = "image/png;base64,"

    static func hasSymbol(_ name: String) -> Bool {
        guard !name.isEmpty, name.utf8.count < 128 else { return false }
        #if os(macOS)
        return NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil
        #else
        return UIImage(systemName: name) != nil
        #endif
    }

    static func isEmoji(_ value: String) -> Bool {
        !value.hasPrefix(imagePrefix) && value.unicodeScalars.contains {
            $0.properties.isEmojiPresentation || $0.value == 0xFE0F
        }
    }

    static func label(for value: String) -> String {
        if value.isEmpty { return "Default" }
        if value.hasPrefix(imagePrefix) { return "Custom image" }
        if let symbol = FeltTrackingSymbol(rawValue: value) { return symbol.title }
        return value
    }

    static func importImage(from url: URL) throws -> String {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }

        // Decode just the thumbnail and encode a small portable copy.
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 64
        ]
        let data = NSMutableData()
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)
        else { throw CocoaError(.fileReadCorruptFile) }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
        return imagePrefix + (data as Data).base64EncodedString()
    }

    private static func thumbnailData(_ value: String) -> Data? {
        guard value.hasPrefix(imagePrefix) else { return nil }
        return Data(base64Encoded: String(value.dropFirst(imagePrefix.count)))
    }

    private static func nativeImage(_ data: Data) -> Image? {
        #if os(macOS)
        NSImage(data: data).map(Image.init(nsImage:))
        #else
        UIImage(data: data).map(Image.init(uiImage:))
        #endif
    }
}
