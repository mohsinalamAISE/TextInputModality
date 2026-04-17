//
// TokenizationBudgetConfig.swift
// TextInputCore
//
// Optional app-bundled `tokenization_config.json` tunes budget heuristics for release.
// Add to the app target (Copy Bundle Resources) next to `tokenizer.model`.
//

import Foundation

enum TokenizationBudgetConfig {

    private static let lock = NSLock()
    private static var cachedCharsPerToken: Double?

    /// UTF-8 bytes per estimated token (lower ⇒ more conservative token counts). Default 4.0.
    static func effectiveCharsPerToken() -> Double {
        lock.lock()
        defer { lock.unlock() }
        if let cached = cachedCharsPerToken { return cached }
        let loaded = readFromAppBundle()
        let clamped = loaded.map { min(8.0, max(2.0, $0)) } ?? 4.0
        cachedCharsPerToken = clamped
        return clamped
    }

    private static func readFromAppBundle() -> Double? {
        guard let url = Bundle.main.url(forResource: "tokenization_config", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return nil }

        if let n = root["charsPerToken"] as? Double { return n }
        if let i = root["charsPerToken"] as? Int { return Double(i) }
        return nil
    }
}
