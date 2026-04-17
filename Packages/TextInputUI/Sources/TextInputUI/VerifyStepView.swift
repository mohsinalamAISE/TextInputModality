//
// VerifyStepView.swift
// TextInputUI
//
// Pre-send confirmation / post-verification step.
//

import SwiftUI

/// Verify step: optional confirmation or verification state in flow (WP-E/F).
public struct VerifyStepView: View {
    let title: String
    let subtitle: String?
    let primaryAction: (() -> Void)?
    let primaryLabel: String

    public init(title: String, subtitle: String? = nil, primaryLabel: String = "Continue", primaryAction: (() -> Void)? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.primaryLabel = primaryLabel
        self.primaryAction = primaryAction
    }

    public var body: some View {
        VStack(spacing: 16) {
            Text(title)
                .font(.headline)
            if let subtitle = subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            if let action = primaryAction {
                Button(primaryLabel, action: action)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding()
    }
}
