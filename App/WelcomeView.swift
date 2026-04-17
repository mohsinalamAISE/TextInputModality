//
// WelcomeView.swift
// App
//
// Onboarding screen 1 — "Meet your thinking twin."
//

import SwiftUI

// MARK: - Welcome screen

struct WelcomeView: View {
    let onContinue: () -> Void

    @State private var greetingVisible = false
    @State private var headingVisible  = false
    @State private var rowsVisible     = false
    @State private var buttonVisible   = false

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12:  return "Good morning"
        case 12..<17: return "Good afternoon"
        default:       return "Good evening"
        }
    }

    var body: some View {
        ZStack {
            Color.cream.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 0) {
                Spacer().frame(height: 64)

                // ── Greeting ──────────────────────────────────
                Text(greeting)
                    .font(.serifItalic(15))
                    .foregroundStyle(Color.inkMuted)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .opacity(greetingVisible ? 1 : 0)
                    .offset(y: greetingVisible ? 0 : 8)
                    .padding(.bottom, 10)

                // ── Heading ───────────────────────────────────
                Text("Meet your\nthinking twin.")
                    .font(.serifBold(38))
                    .foregroundStyle(Color.inkDark)
                    .lineSpacing(2)
                    .padding(.horizontal, 28)
                    .opacity(headingVisible ? 1 : 0)
                    .offset(y: headingVisible ? 0 : 12)

                Spacer().frame(height: 48)

                // ── Feature rows ──────────────────────────────
                VStack(spacing: 0) {
                    ForEach(Array(OnboardingFeature.all.enumerated()), id: \.offset) { idx, f in
                        FeatureRowView(feature: f)
                            .opacity(rowsVisible ? 1 : 0)
                            .offset(y: rowsVisible ? 0 : 8)
                            .animation(
                                .spring(response: 0.45, dampingFraction: 0.82)
                                    .delay(Double(idx) * 0.06),
                                value: rowsVisible
                            )

                        if idx < OnboardingFeature.all.count - 1 {
                            Divider()
                                .overlay(Color.borderSubtle)
                                .padding(.leading, 60)
                        }
                    }
                }
                .padding(.horizontal, 28)

                Spacer()

                // ── CTA ───────────────────────────────────────
                DarkPillButton(title: "Let's go", isEnabled: true, action: onContinue)
                    .padding(.horizontal, 28)
                    .padding(.bottom, 48)
                    .opacity(buttonVisible ? 1 : 0)
                    .offset(y: buttonVisible ? 0 : 16)
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.4).delay(0.10))  { greetingVisible = true }
            withAnimation(.spring(response: 0.55, dampingFraction: 0.82).delay(0.20)) { headingVisible  = true }
            withAnimation(.spring(response: 0.50, dampingFraction: 0.82).delay(0.38)) { rowsVisible     = true }
            withAnimation(.spring(response: 0.45, dampingFraction: 0.80).delay(0.55)) { buttonVisible   = true }
        }
    }
}

// MARK: - Feature data model

struct OnboardingFeature {
    let systemImage: String
    let title: String
    let subtitle: String

    static let all: [OnboardingFeature] = [
        .init(systemImage: "checkmark.shield", title: "On-device.",     subtitle: "Always yours."),
        .init(systemImage: "sparkles",         title: "Thinks like you.", subtitle: "Grows with you."),
        .init(systemImage: "chevron.right.2",  title: "Two moves.",     subtitle: "Your lens. Your words."),
    ]
}

// MARK: - Feature row

private struct FeatureRowView: View {
    let feature: OnboardingFeature

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.cardSurface)
                    .frame(width: 40, height: 40)
                Image(systemName: feature.systemImage)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Color.inkMuted)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(feature.title)
                    .font(.system(size: 16, weight: .bold, design: .serif))
                    .foregroundStyle(Color.inkDark)
                Text(feature.subtitle)
                    .font(.serifItalic(14))
                    .foregroundStyle(Color.inkMuted)
            }

            Spacer()
        }
        .padding(.vertical, 18)
    }
}
