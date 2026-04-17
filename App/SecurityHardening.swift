//
// SecurityHardening.swift
// App
//
// Sandbox checks, secure temp directories, and safe logging defaults.
//

import Foundation

/// Utilities for temp files and sandbox validation.
public enum SecurityHardening {

    /// File protection option for sensitive temp files (WP-L).
    public static let tempFileProtection: FileProtectionType = .complete

    /// Creates a temporary directory with NSFileProtectionComplete.
    /// Use for ODR unpacking or any temp files that must not be readable when device is locked.
    /// - Returns: URL of the created directory, or nil on failure.
    public static func createSecureTempDirectory() -> URL? {
        let tmp = FileManager.default.temporaryDirectory
        let subdir = tmp.appendingPathComponent(UUID().uuidString, isDirectory: true)
        do {
            try FileManager.default.createDirectory(
                at: subdir,
                withIntermediateDirectories: true,
                attributes: [.protectionKey: tempFileProtection]
            )
            return subdir
        } catch {
            return nil
        }
    }

    /// Writes data to a file with NSFileProtectionComplete.
    public static func writeSecure(data: Data, to url: URL) throws {
        try data.write(to: url, options: [.atomic, .completeFileProtection])
    }

    /// Validates that the app is running in the expected sandbox (no escape).
    /// - Returns: true if app container is present and writable.
    public static func validateSandbox() -> Bool {
        guard let doc = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return false }
        return FileManager.default.isWritableFile(atPath: doc.path)
    }

    /// Log message that must never contain PII. Use for diagnostics only; no user content.
    /// Avoids PII in diagnostic logs.
    public static func logDiagnostic(_ message: String) {
        #if DEBUG
        print("[TextInput] \(message)")
        #endif
    }
}
