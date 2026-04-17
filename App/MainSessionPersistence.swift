//
// MainSessionPersistence.swift
// App
//
// Persists main chat session locally so returning users keep their thread and draft.
//

import Foundation

enum MainSessionPersistence {

    /// Bump when `Snapshot` shape changes; implement migration in `migrate(_:)`.
    static let currentSchemaVersion = 1

    private static let subdirectory = "TextInputModality"
    /// Canonical on-disk file (version lives inside JSON as `schemaVersion`).
    private static let fileName = "main_session.json"
    /// Earlier builds wrote this filename; `load()` migrates to `fileName` when present.
    private static let legacyFileName = "main_session_v1.json"

    /// When set (unit tests only), session files live under `…/TextInputModality/` beneath this URL instead of Application Support.
    internal static var storageRootOverrideForTesting: URL?

    struct Snapshot: Codable, Equatable {
        var schemaVersion: Int
        var messages: [Line]
        var inputDraft: String
        var sentContextTokens: Int

        enum CodingKeys: String, CodingKey {
            case schemaVersion
            case messages
            case inputDraft
            case sentContextTokens
        }

        init(
            schemaVersion: Int = MainSessionPersistence.currentSchemaVersion,
            messages: [Line],
            inputDraft: String,
            sentContextTokens: Int
        ) {
            self.schemaVersion = schemaVersion
            self.messages = messages
            self.inputDraft = inputDraft
            self.sentContextTokens = sentContextTokens
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            schemaVersion = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
            messages = try c.decodeIfPresent([Line].self, forKey: .messages) ?? []
            inputDraft = try c.decodeIfPresent(String.self, forKey: .inputDraft) ?? ""
            sentContextTokens = try c.decodeIfPresent(Int.self, forKey: .sentContextTokens) ?? 0
        }
    }

    struct Line: Codable, Equatable {
        var role: String
        var content: String
    }

    private static var sessionDirectoryURL: URL? {
        let base: URL
        if let override = storageRootOverrideForTesting {
            base = override
        } else {
            guard let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
                return nil
            }
            base = appSupport
        }
        return base.appendingPathComponent(subdirectory, isDirectory: true)
    }

    private static var sessionFileURL: URL? {
        sessionDirectoryURL?.appendingPathComponent(fileName, isDirectory: false)
    }

    private static var legacySessionFileURL: URL? {
        sessionDirectoryURL?.appendingPathComponent(legacyFileName, isDirectory: false)
    }

    /// Pretty-printed JSON for user export (Files, AirDrop, etc.).
    static func encodeForExport(_ snapshot: Snapshot) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(snapshot)
    }

    /// Loads the persisted session, applies schema migrations, re-saves when upgraded or when read from the legacy path.
    static func load() -> Snapshot? {
        guard let (fileURL, isLegacyFile) = resolveExistingSessionURL() else { return nil }
        do {
            let data = try Data(contentsOf: fileURL)
            let decoded = try JSONDecoder().decode(Snapshot.self, from: data)
            let migrated = migrate(decoded)
            let shouldRewrite =
                isLegacyFile
                || migrated.schemaVersion != decoded.schemaVersion
            if shouldRewrite {
                save(migrated)
            }
            if isLegacyFile {
                try? FileManager.default.removeItem(at: fileURL)
            }
            return migrated
        } catch {
            return nil
        }
    }

    static func save(_ snapshot: Snapshot) {
        guard let url = sessionFileURL else { return }
        var toStore = snapshot
        toStore.schemaVersion = currentSchemaVersion
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(toStore)
            try data.write(to: url, options: .atomic)
        } catch {
            // Best-effort persistence; avoid surfacing I/O errors in UI.
        }
    }

    /// Removes the canonical session file (and legacy filename if it still exists).
    static func clear() {
        if let url = sessionFileURL, FileManager.default.fileExists(atPath: url.path) {
            try? FileManager.default.removeItem(at: url)
        }
        if let legacy = legacySessionFileURL, FileManager.default.fileExists(atPath: legacy.path) {
            try? FileManager.default.removeItem(at: legacy)
        }
    }

    // MARK: - Migration

    private static func resolveExistingSessionURL() -> (url: URL, isLegacy: Bool)? {
        if let canonical = sessionFileURL, FileManager.default.fileExists(atPath: canonical.path) {
            return (canonical, false)
        }
        if let legacy = legacySessionFileURL, FileManager.default.fileExists(atPath: legacy.path) {
            return (legacy, true)
        }
        return nil
    }

    /// Forward-migrate older `schemaVersion` values. Add one `case` per hop when `currentSchemaVersion` increases.
    private static func migrate(_ snapshot: Snapshot) -> Snapshot {
        var s = snapshot
        if s.schemaVersion < 1 { s.schemaVersion = 1 }
        while s.schemaVersion < currentSchemaVersion {
            let prior = s.schemaVersion
            switch s.schemaVersion {
            case 1:
                // Future: migrate v1 payload to v2 keys/defaults here.
                s.schemaVersion = 2
            case 2:
                // Future: v2 -> v3
                s.schemaVersion = 3
            default:
                s.schemaVersion = currentSchemaVersion
            }
            if s.schemaVersion == prior {
                s.schemaVersion = currentSchemaVersion
            }
        }
        return s
    }
}
