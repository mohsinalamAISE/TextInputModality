//
// ThinkingModeView.swift
// App
//
// Onboarding screen 2 — "Choose your thinking mode."
//

import SwiftUI

enum ThinkingMode: String, CaseIterable {
    case solo = "Solo"
    case dual = "Dual"

    var subtitle: String {
        switch self {
        case .solo: return "One lens. Deep focus."
        case .dual: return "Two minds. Sharper thinking."
        }
    }
}

// MARK: - View

struct ThinkingModeView: View {
    let onContinue: (ThinkingMode) -> Void

    @State private var selected: ThinkingMode = .solo
    @State private var contentVisible = false

    var body: some View {
        ZStack {
            Color.cream.ignoresSafeArea()

            VStack(spacing: 0) {
                // ── Top bar ───────────────────────────────────
                topBar

                Spacer()

                // ── Title ─────────────────────────────────────
                VStack(alignment: .leading, spacing: 0) {
                    Text("Choose your\nthinking mode.")
                        .font(.serifBold(32))
                        .foregroundStyle(Color.inkDark)
                        .lineSpacing(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 28)
                        .padding(.bottom, 24)

                    // ── Mode cards ────────────────────────────
                    VStack(spacing: 12) {
                        ForEach(ThinkingMode.allCases, id: \.self) { mode in
                            ModeOptionCard(
                                mode: mode,
                                isSelected: selected == mode,
                                onTap: {
                                    withAnimation(.spring(response: 0.28, dampingFraction: 0.75)) {
                                        selected = mode
                                    }
                                }
                            )
                        }
                    }
                    .padding(.horizontal, 28)

                    // ── Hint ──────────────────────────────────
                    Text("You can change this any time.")
                        .font(.serifItalic(13))
                        .foregroundStyle(Color.inkMuted)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 16)
                }
                .opacity(contentVisible ? 1 : 0)
                .offset(y: contentVisible ? 0 : 14)

                Spacer().frame(height: 40)

                // ── CTA ───────────────────────────────────────
                DarkPillButton(title: "Continue", isEnabled: true) {
                    onContinue(selected)
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 48)
                .opacity(contentVisible ? 1 : 0)
                .offset(y: contentVisible ? 0 : 16)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.50, dampingFraction: 0.82).delay(0.15)) {
                contentVisible = true
            }
        }
    }

    // MARK: Top bar

    private var topBar: some View {
        VStack(spacing: 10) {
            Text("lillup")
                .font(.serifItalic(15))
                .foregroundStyle(Color.inkMuted)

            LillupSphere(size: 48)

            LillupStepDots(total: 3, current: 1)
        }
        .padding(.top, 20)
    }
}

// MARK: - Mode option card

private struct ModeOptionCard: View {
    let mode: ThinkingMode
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 14) {
                // Radio circle
                ZStack {
                    Circle()
                        .strokeBorder(
                            isSelected ? Color.terra : Color.inkDark.opacity(0.22),
                            lineWidth: isSelected ? 0 : 1.5
                        )
                        .background(
                            Circle().fill(isSelected ? Color.terra : Color.white)
                        )
                        .frame(width: 24, height: 24)

                    if isSelected {
                        Circle()
                            .fill(Color.white)
                            .frame(width: 9, height: 9)
                    }
                }
                .animation(.spring(response: 0.22, dampingFraction: 0.7), value: isSelected)

                VStack(alignment: .leading, spacing: 3) {
                    Text(mode.rawValue)
                        .font(.system(size: 17, weight: .bold, design: .serif))
                        .foregroundStyle(Color.inkDark)
                    Text(mode.subtitle)
                        .font(.serifItalic(14))
                        .foregroundStyle(Color.inkMuted)
                }

                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 18)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(isSelected ? Color.selectedTint : Color.cardSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(
                        isSelected ? Color.borderSelected : Color.clear,
                        lineWidth: 1.5
                    )
            )
        }
        .buttonStyle(ScalePress())
    }
}
