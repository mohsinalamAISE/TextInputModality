//
// OnboardingGate.swift
// App
//
// Single source of truth for first-launch onboarding completion (mirrors @AppStorage in RootView).
//

import Foundation

enum OnboardingGate {
    /// Key used by `RootView` and `@AppStorage` for the onboarding → main shell transition.
    static let appStorageKey = "onboardingComplete"

    static func isComplete(in defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: appStorageKey)
    }

    static func setComplete(_ value: Bool, in defaults: UserDefaults = .standard) {
        defaults.set(value, forKey: appStorageKey)
    }
}
