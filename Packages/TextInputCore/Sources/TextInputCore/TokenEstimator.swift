//
// TokenEstimator.swift
// TextInputCore
//
// Release path: NLTokenizer + UTF-8 length divided by `TokenizationBudgetConfig.effectiveCharsPerToken()`
// (tunable via `tokenization_config.json` in the app bundle). For audit-grade counts, bundle a
// SentencePiece / HF pipeline and replace this module behind the same `InputControlling` contract.
//

import Foundation
import NaturalLanguage

enum TokenEstimator {
    /// Upper bound on raw user text length (characters) before heavy work.
    private static let maxCharsToScan = 500_000

    static func estimatedTokenCount(for text: String) -> Int {
        guard !text.isEmpty else { return 0 }
        let capped = text.count > maxCharsToScan ? String(text.prefix(maxCharsToScan)) : text

        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.string = capped
        var words = 0
        tokenizer.enumerateTokens(in: capped.startIndex..<capped.endIndex) { _, _ in
            words += 1
            return true
        }

        let utf8 = capped.utf8.count
        let cpt = TokenizationBudgetConfig.effectiveCharsPerToken()
        let byteApprox = max(1, Int(ceil(Double(utf8) / cpt)))
        return max(words, byteApprox)
    }
}
