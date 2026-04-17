//
// TheWallLockView.swift
// TextInputUI
//
// Hard-cap / “wall” lock — send disabled when at cap or resources unavailable.
//

import SwiftUI

/// The Wall lock: shown when at token cap or when Send is locked by ODR; otherwise "Ready to send" (WP-E/F).
public struct TheWallLockView: View {
    /// Locked due to token cap (32,768).
    let isLocked: Bool
    /// Locked due to model not ready (ODR degraded / not downloaded). When true, show locked icon and ODR message.
    let sendLockedByODR: Bool
    /// Message to show when sendLockedByODR is true (e.g. Wi‑Fi download required).
    let odrLockMessage: String?

    private var isSendLocked: Bool { isLocked || sendLockedByODR }

    let hasInput: Bool

    public init(isLocked: Bool, sendLockedByODR: Bool = false, odrLockMessage: String? = nil, hasInput: Bool = false) {
        self.isLocked = isLocked
        self.sendLockedByODR = sendLockedByODR
        self.odrLockMessage = odrLockMessage
        self.hasInput = hasInput
    }

    private var statusText: String {
        if isLocked { return "At token limit — send disabled" }
        if sendLockedByODR { return odrLockMessage ?? "Text send is unavailable. Download over Wi‑Fi to enable." }
        if hasInput { return "Ready to send" }
        return "Type to begin"
    }

    private var statusColor: Color {
        if isLocked { return .red }
        if sendLockedByODR { return .secondary }
        return .secondary
    }

    public var body: some View {
        HStack(spacing: 8) {
            Image(systemName: isSendLocked ? "lock.fill" : "lock.open")
                .foregroundColor(isLocked ? .red : .secondary)
            Text(statusText)
                .font(.subheadline)
                .foregroundColor(statusColor)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }
}
