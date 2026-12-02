import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Small attachments travel with the draft and journal snapshot, so removing or
/// duplicating an entry does not orphan files or references.
struct JournalAttachment: Codable, Equatable, Identifiable {
    var id: UUID = UUID()
    let fileName: String
    let type: String
    let data: Data

    static let byteLimit = 24 * 1024 * 1024

    // The recorder and the final attachment check use the same entry budget.
    static func remainingBytes(after items: [Self]?) -> Int {
        byteLimit - (items ?? []).reduce(0) { $0 + $1.data.count }
    }

    // File, voice and asynchronous photo imports share the same draft limit.
    func appended(to items: [Self]?) throws -> [Self] {
        guard data.count <= Self.remainingBytes(after: items) else { throw Failure.tooLarge }
        return (items ?? []) + [self]
    }

    enum Failure: LocalizedError {
        case tooLarge, invalidImage
        var errorDescription: String? {
            switch self {
            case .tooLarge: "An entry can contain up to 24 MB of attachments."
            case .invalidImage: "Felt couldn’t open that photograph."
            }
        }
    }

    static func file(at url: URL) throws -> Self {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        let metadata = try url.resourceValues(forKeys: [.fileSizeKey, .contentTypeKey])
        guard (metadata.fileSize ?? 0) <= byteLimit else { throw Failure.tooLarge }
        let data = try Data(contentsOf: url)
        guard data.count <= byteLimit else { throw Failure.tooLarge }
        return Self(fileName: url.lastPathComponent, type: metadata.contentType?.identifier ?? UTType.data.identifier, data: data)
    }

    static func photo(_ data: Data) throws -> Self {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 1_800
        ]
        let compressed = NSMutableData()
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              let destination = CGImageDestinationCreateWithData(compressed, UTType.jpeg.identifier as CFString, 1, nil)
        else { throw Failure.invalidImage }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.84] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw Failure.invalidImage }
        return Self(fileName: "Photo.jpg", type: UTType.jpeg.identifier, data: compressed as Data)
    }

    var symbol: String {
        let kind = UTType(type) ?? .data
        if kind.conforms(to: .image) { return "photo" }
        if kind.conforms(to: .audio) { return "waveform" }
        return "doc"
    }
}
