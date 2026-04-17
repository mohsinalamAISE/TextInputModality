//
// BlockAndOfferModal.swift
// TextInputUI
//
// Safety block and alternate-offer modal.
//

import SwiftUI

/// Block & Offer modal: shown when safety filter blocks or at token cap; offers refusal/Compress (WP-E/F).
public struct BlockAndOfferModal: View {
    let title: String
    let message: String
    let secondaryButtonTitle: String?
    let secondaryAction: (() -> Void)?
    let onDismiss: () -> Void

    public init(
        title: String = "Content not sent",
        message: String,
        secondaryButtonTitle: String? = nil,
        secondaryAction: (() -> Void)? = nil,
        onDismiss: @escaping () -> Void
    ) {
        self.title = title
        self.message = message
        self.secondaryButtonTitle = secondaryButtonTitle
        self.secondaryAction = secondaryAction
        self.onDismiss = onDismiss
    }

    public var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.largeTitle)
                .foregroundColor(.orange)
            Text(title)
                .font(.headline)
            Text(message)
                .font(.body)
                .multilineTextAlignment(.center)
                .padding()
            HStack(spacing: 12) {
                if let title = secondaryButtonTitle, let action = secondaryAction {
                    Button(title, action: action)
                        .buttonStyle(.bordered)
                }
                Button("OK", action: onDismiss)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .shadow(radius: 8)
    }
}
