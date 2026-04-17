//
// ODRManifest.swift
// ODRManager
//
// Application-layer `manifest.json` — tags, SHA-256 hashes, versions, compatibility rules.
//

import Foundation

/// On-demand resource manifest. Each tag entry includes a SHA-256 for verify-before-use.
public struct ODRManifest: Codable, Sendable {
    public let version: String
    public let tags: [ODRTagEntry]
    public let compatibility: Compatibility?

    public struct ODRTagEntry: Codable, Sendable {
        public let tag: String
        public let sha256: String
        public let version: String
    }

    public struct Compatibility: Codable, Sendable {
        public let minOSVersion: String?
    }
}
