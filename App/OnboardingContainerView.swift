//
// OnboardingContainerView.swift
// App
//
// Manages the 3-screen onboarding flow:
//   Step 0 → WelcomeView
//   Step 1 → ThinkingModeView
//   Step 2 → HomeView (input selection)
// Once the user taps "Let's think" (Type it) → onComplete() is called
// and TextInputApp switches to MainInputView permanently.
//

import SwiftUI

struct OnboardingContainerView: View {
    /// Called when onboarding finishes — parent sets `onboardingComplete = true`.
    let onComplete: () -> Void

    @State private var step: Int = 0
    @State private var selectedMode: ThinkingMode = .solo

    var body: some View {
        ZStack {
            // Each screen slides in from the right (leading edge) using an offset
            switch step {
            case 0:
                WelcomeView(onContinue: advance)
                    .transition(stepTransition)

            case 1:
                ThinkingModeView { mode in
                    selectedMode = mode
                    advance()
                }
                .transition(stepTransition)

            case 2:
                HomeView(
                    thinkingMode: selectedMode,
                    onBack: goBack,
                    onTypeIt: onComplete
                )
                .transition(stepTransition)

            default:
                EmptyView()
            }
        }
        .animation(.spring(response: 0.42, dampingFraction: 0.88), value: step)
    }

    // MARK: Navigation

    private func advance() {
        step = min(step + 1, 2)
    }

    private func goBack() {
        step = max(step - 1, 0)
    }

    // Slide in from right, slide out to left
    private var stepTransition: AnyTransition {
        .asymmetric(
            insertion: .move(edge: .trailing).combined(with: .opacity),
            removal:   .move(edge: .leading).combined(with: .opacity)
        )
    }
}
