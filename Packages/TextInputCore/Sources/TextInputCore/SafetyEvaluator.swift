//
// SafetyEvaluator.swift
// TextInputCore
//
// Lightweight on-device checks before send. Replace/extend when a policy engine ships.
//

import Foundation

enum SafetyEvaluator {
    /// Maximum single-turn user message length (characters) after normalize.
    private static let maxUserChars = 200_000

    enum Result: Sendable, Equatable {
        case ok
        case blocked
    }

    static func evaluateUserTurn(_ normalized: String) -> Result {
        if normalized.isEmpty { return .blocked }

        if normalized.count > maxUserChars { return .blocked }

        return .ok
    }
}
