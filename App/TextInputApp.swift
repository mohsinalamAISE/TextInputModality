//
// TextInputApp.swift
// App
//
// iOS app entry point. Main pipeline + inference are created in `MainInputView` (bridge + orchestrator + Gemma).
//

import SwiftUI

@main
struct TextInputApp: App {
    @StateObject private var odrCoordinator = ODRCoordinator()
    @StateObject private var massUserRuntimeSignals = MassUserRuntimeSignals()

    init() {
        if SecurityHardening.validateSandbox() {
            SecurityHardening.logDiagnostic("Sandbox validated")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView(odrCoordinator: odrCoordinator)
                .environmentObject(massUserRuntimeSignals)
        }
    }
}

// MARK: - Root view (handles onboarding gate)

private struct RootView: View {
    let odrCoordinator: ODRCoordinator

    @AppStorage(OnboardingGate.appStorageKey) private var onboardingComplete = false

    var body: some View {
        ZStack {
            if onboardingComplete {
                MainInputView(odrCoordinator: odrCoordinator)
                    .transition(.opacity)
            } else {
                OnboardingContainerView {
                    withAnimation(.easeInOut(duration: 0.45)) {
                        onboardingComplete = true
                    }
                }
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.40), value: onboardingComplete)
    }
}
