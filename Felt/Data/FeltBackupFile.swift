import CommonCrypto
import CryptoKit
import Foundation
import SwiftUI
import UniformTypeIdentifiers

/// A versioned envelope lets the importer identify Felt files and request a
/// password before decoding or showing any backed-up records.
struct FeltBackupFile: Codable {
    private var format = "com.galek.felt.backup"
    private var version = 1
    private let salt: Data?
    private let payload: Data

    var needsPassword: Bool { salt != nil }

    init(backup: FeltBackup, password: String?) throws {
        let data = try JSONEncoder().encode(backup)
        if let password {
            var generator = SystemRandomNumberGenerator()
            let salt = Data((0..<16).map { _ in UInt8.random(in: .min ... .max, using: &generator) })
            let sealed = try AES.GCM.seal(data, using: Self.key(password: password, salt: salt))
            guard let ciphertext = sealed.combined else { throw FeltBackupError.keyDerivation }
            self.salt = salt
            payload = ciphertext
        } else {
            salt = nil
            payload = data
        }
    }

    func open(password: String?) throws -> FeltBackup {
        let data: Data
        if let salt {
            guard let password, !password.isEmpty else { throw FeltBackupError.passwordRequired }
            let key = try Self.key(password: password, salt: salt)
            do {
                data = try AES.GCM.open(AES.GCM.SealedBox(combined: payload), using: key)
            } catch {
                throw FeltBackupError.wrongPassword
            }
        } else {
            data = payload
        }
        // Decode the version separately so a future archive with a different
        // shape reports a version mismatch instead of a corrupt file.
        struct Header: Decodable { let version: Int }
        let decoder = JSONDecoder()
        guard let header = try? decoder.decode(Header.self, from: data) else { throw FeltBackupError.unrecognized }
        guard header.version == 1 else { throw FeltBackupError.unsupportedVersion }
        guard let backup = try? decoder.decode(FeltBackup.self, from: data) else { throw FeltBackupError.unrecognized }
        return backup
    }

    static func decode(_ data: Data) throws -> Self {
        guard let file = try? JSONDecoder().decode(Self.self, from: data),
              file.format == "com.galek.felt.backup",
              file.salt.map({ $0.count == 16 }) ?? true else { throw FeltBackupError.unrecognized }
        guard file.version == 1 else { throw FeltBackupError.unsupportedVersion }
        return file
    }

    static func read(at url: URL) throws -> Self {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }

        // File coordination gives the provider time to materialize an iCloud
        // placeholder and reads a stable file if another process is writing it.
        var coordinatedError: NSError?
        var contents: Result<Data, Error>?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinatedError) { location in
            contents = Result { try Data(contentsOf: location, options: .mappedIfSafe) }
        }
        if let coordinatedError { throw coordinatedError }
        guard let contents else { throw FeltBackupError.unrecognized }
        return try decode(contents.get())
    }

    private static func key(password: String, salt: Data) throws -> SymmetricKey {
        guard !password.isEmpty else { throw FeltBackupError.passwordRequired }
        // Version 1 uses PBKDF2-HMAC-SHA256 with 600,000 rounds and a per-file
        // salt. CryptoKit generates the independent AES-GCM nonce.
        var derived = [UInt8](repeating: 0, count: 32)
        let status = password.utf8CString.withUnsafeBufferPointer { characters in
            salt.withUnsafeBytes { bytes in
                CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), characters.baseAddress, characters.count - 1,
                                     bytes.bindMemory(to: UInt8.self).baseAddress, bytes.count,
                                     CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), 600_000, &derived, 32)
            }
        }
        guard status == kCCSuccess else { throw FeltBackupError.keyDerivation }
        return SymmetricKey(data: derived)
    }
}

/// Save through Apple's document picker so the same file can go to iCloud
/// Drive, or to any other destination the user selects.
struct FeltBackupDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.json]
    let data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw FeltBackupError.unrecognized }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
