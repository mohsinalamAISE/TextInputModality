//
// TextNormalizer.swift
// TextInputCore
//

import Foundation

enum TextNormalizer {
    /// NFC trim + newline normalization for consistent tokenization and safety scans.
    static func normalizeUserText(_ text: String) -> String {
        var s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        s = s.precomposedStringWithCanonicalMapping
        // Collapse runs of whitespace inside the string for stable counting
        let parts = s.split(whereSeparator: { $0.isNewline || $0.isWhitespace })
        return parts.joined(separator: " ")
    }
}
