//
// ODRFallbackDelivery.swift
// ODRManager
//
// Fallback when primary ODR fails — bundled tokenizer path, degraded send, Wi‑Fi messaging.
//

import Foundation

/// Fallback when primary on-demand delivery fails or is unavailable.
public final class ODRFallbackDeliveryManager: @unchecked Sendable {

    public enum DegradedReason {
        case odrUnavailable
        case networkUnavailable
        case verificationFailed
    }

    private var isDegraded = false
    private var degradedReason: DegradedReason?

    public init() {}

    /// Call when primary ODR fails. Enables fallback path and locks Send in degraded mode.
    public func enterDegradedMode(reason: DegradedReason) {
        isDegraded = true
        degradedReason = reason
    }

    /// Exits degraded mode when primary ODR becomes available again.
    public func exitDegradedMode() {
        isDegraded = false
        degradedReason = nil
    }

    /// Whether the app is currently using fallback (Send locked, Wi‑Fi messaging).
    public var isInDegradedMode: Bool { isDegraded }

    /// Reason for degraded mode (for UI messaging).
    public var currentDegradedReason: DegradedReason? { degradedReason }

    /// Returns true if bundled fallback tokenizer is present and usable.
    public func hasBundledFallbackTokenizer() -> Bool {
        guard let url = Bundle.main.url(forResource: "fallback_tokenizer", withExtension: "model", subdirectory: nil)
            ?? Bundle.main.url(forResource: "tokenizer_fallback", withExtension: "model", subdirectory: nil) else {
            return false
        }
        return (try? Data(contentsOf: url)) != nil
    }

    /// Wi‑Fi-only messaging string for degraded UI.
    public static var wifiOnlyMessage: String {
        "Text send is unavailable. Download the language model over Wi‑Fi to enable."
    }
}
