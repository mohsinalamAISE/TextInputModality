//
// CoreHapticsIntegration.swift
// App
//
// Core Haptics — `.ahap` patterns for resistance, lock, and warning moments.
//

import Foundation
import CoreHaptics

/// Plays bundled `.ahap` patterns at key UX moments.
public final class CoreHapticsIntegration: @unchecked Sendable {

    public enum Pattern: String, CaseIterable {
        case resistanceAt95 = "resistance_at_95"
        case rubberbandAtLock = "rubberband_at_lock"
        case warningPulse = "warning_pulse"
    }

    private var engine: CHHapticEngine?
    private let bundle: Bundle

    public init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    /// Call when token usage reaches 95% (resistance feel).
    public func playResistanceAt95() {
        play(.resistanceAt95)
    }

    /// Call when The Wall lock engages (rubberband at lock).
    public func playRubberbandAtLock() {
        play(.rubberbandAtLock)
    }

    /// Call for warning (e.g. approaching cap).
    public func playWarningPulse() {
        play(.warningPulse)
    }

    private func play(_ pattern: Pattern) {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        if engine == nil {
            do {
                engine = try CHHapticEngine()
                try engine?.start()
            } catch {
                return
            }
        }
        guard let url = bundle.url(forResource: pattern.rawValue, withExtension: "ahap", subdirectory: "Resources/Haptics")
            ?? bundle.url(forResource: pattern.rawValue, withExtension: "ahap") else {
            return
        }
        do {
            try engine?.playPattern(from: url)
        } catch {
            _ = error
        }
    }
}
