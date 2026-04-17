//
// LillupTheme.swift
// App
//
// Shared design tokens extracted from the Lillup Figma design system.
//

import SwiftUI

// MARK: - Colour palette

extension Color {
    /// Main screen background — warm cream
    static let cream       = Color(red: 0.937, green: 0.910, blue: 0.863)
    /// Card surface (slightly lighter)
    static let cardSurface = Color(red: 0.961, green: 0.945, blue: 0.918)
    /// Selected card tint — peach
    static let selectedTint = Color(red: 0.957, green: 0.890, blue: 0.851)
    /// Primary text — warm near-black
    static let inkDark     = Color(red: 0.176, green: 0.141, blue: 0.086)
    /// Muted / subtitle — warm brown
    static let inkMuted    = Color(red: 0.545, green: 0.451, blue: 0.333)
    /// Orange accent — orb glow, buttons, selected states
    static let terra       = Color(red: 0.97, green: 0.44, blue: 0.10)
    /// Disabled / unselected border
    static let borderSubtle = Color(red: 0.176, green: 0.141, blue: 0.086).opacity(0.12)
    /// Selected card border
    static let borderSelected = Color(red: 0.769, green: 0.384, blue: 0.180).opacity(0.45)
}

// MARK: - Typography helpers

extension Font {
    /// Headline serif — bold, used for screen titles
    static func serifBold(_ size: CGFloat) -> Font {
        .system(size: size, weight: .bold, design: .serif)
    }
    /// Serif italic — wordmark, subtitles, flavour text
    static func serifItalic(_ size: CGFloat) -> Font {
        .system(size: size, design: .serif).italic()
    }
}

// MARK: - Sphere view (bronze 3-D ball from the designs)

struct LillupSphere: View {
    var size: CGFloat = 56

    var body: some View {
        ZStack {
            // Base shadow
            Ellipse()
                .fill(Color.black.opacity(0.12))
                .frame(width: size * 0.85, height: size * 0.20)
                .offset(y: size * 0.46)
                .blur(radius: size * 0.06)

            // Sphere gradient — vivid orange
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color(red: 1.00, green: 0.74, blue: 0.28),   // bright orange-gold
                            Color(red: 0.97, green: 0.44, blue: 0.10),   // vivid orange
                            Color(red: 0.72, green: 0.22, blue: 0.04),   // deep orange-red
                        ],
                        center: .init(x: 0.35, y: 0.28),
                        startRadius: 0,
                        endRadius: size * 0.65
                    )
                )
                .frame(width: size, height: size)

            // Rim light on the left edge for 3-D depth
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(red: 0.95, green: 0.55, blue: 0.15).opacity(0.35), Color.clear],
                        center: .init(x: 0.78, y: 0.72),
                        startRadius: 0,
                        endRadius: size * 0.5
                    )
                )
                .frame(width: size, height: size)

            // Specular highlight
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [Color.white.opacity(0.65), Color.clear],
                        center: .center,
                        startRadius: 0,
                        endRadius: size * 0.22
                    )
                )
                .frame(width: size * 0.42, height: size * 0.30)
                .offset(x: -size * 0.12, y: -size * 0.18)
                .blur(radius: size * 0.02)
        }
        .accessibilityHidden(true)
        .frame(width: size, height: size + size * 0.2)
    }
}

// MARK: - Step dot indicator

struct LillupStepDots: View {
    let total: Int
    let current: Int              // 0-based

    // Figma: green = completed, terra-dash = active, faint = upcoming
    private let dotSize: CGFloat = 7
    private let dashWidth: CGFloat = 18

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<total, id: \.self) { i in
                if i < current {
                    // Completed — green dot
                    Circle()
                        .fill(Color(red: 0.42, green: 0.65, blue: 0.42))
                        .frame(width: dotSize, height: dotSize)
                } else if i == current {
                    // Active — terracotta elongated dash
                    Capsule()
                        .fill(Color.terra)
                        .frame(width: dashWidth, height: dotSize)
                } else {
                    // Upcoming — faint dot
                    Circle()
                        .fill(Color.inkDark.opacity(0.18))
                        .frame(width: dotSize, height: dotSize)
                }
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.75), value: current)
    }
}

// MARK: - Primary button style (dark pill)

struct DarkPillButton: View {
    let title: String
    let isEnabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(isEnabled ? Color.white : Color.inkDark.opacity(0.35))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 17)
                .background(
                    isEnabled ? Color.inkDark : Color.inkDark.opacity(0.13),
                    in: Capsule()
                )
        }
        .disabled(!isEnabled)
        .buttonStyle(ScalePress())
    }
}

// MARK: - Scale-on-press button style

struct ScalePress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.spring(response: 0.16, dampingFraction: 0.7), value: configuration.isPressed)
    }
}
