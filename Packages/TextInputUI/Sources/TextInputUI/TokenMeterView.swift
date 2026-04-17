//
// TokenMeterView.swift
// TextInputUI
//
// Token meter ring — usage vs budget cap.
//

import SwiftUI

/// Large token meter ring matching the design spec.
/// Stroke colour: neutral below 90 %, amber 90–100 %, red at 100 %.
public struct TokenMeterView: View {
    public let used: Int
    public let cap: Int

    public init(used: Int, cap: Int = 32_768) {
        self.used = used
        self.cap = cap
    }

    // MARK: Derived values

    private var fraction: Double {
        guard cap > 0 else { return 0 }
        return min(1.0, Double(used) / Double(cap))
    }

    /// Minimum visible arc so a single typed character already shows a sliver.
    private static let minArc: Double = 0.012

    private var displayFraction: Double {
        guard used > 0 else { return 0 }
        return max(fraction, Self.minArc)
    }

    // Amber (warning / resistance), red (at-cap)
    public static let amber = Color(red: 0.97, green: 0.65, blue: 0.14)

    // MARK: Body

    @Environment(\.colorScheme) private var colorScheme

    // Default arc colour: light red in light mode, blue in dark mode
    private var defaultArcColor: Color {
        colorScheme == .dark
            ? Color(red: 0.30, green: 0.55, blue: 0.95)   // soft blue
            : Color(red: 0.85, green: 0.28, blue: 0.28)   // light red
    }

    public var ringColor: Color {
        if fraction >= 1.0 { return .red }
        if fraction >= 0.90 { return Self.amber }
        return defaultArcColor
    }

    public var body: some View {
        ZStack {
            // Track
            Circle()
                .stroke(Color.primary.opacity(0.10), lineWidth: 7)

            // Progress arc
            Circle()
                .trim(from: 0, to: displayFraction)
                .stroke(ringColor,
                        style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut(duration: 0.3), value: displayFraction)
                .animation(.easeInOut(duration: 0.4), value: ringColor == .red)
        }
        .frame(width: 200, height: 200)
    }
}
