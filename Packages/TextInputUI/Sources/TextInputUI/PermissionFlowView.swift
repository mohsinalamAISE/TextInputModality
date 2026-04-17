//
// PermissionFlowView.swift
// TextInputUI
//
// Network and on-demand resource permission prompts.
//

import SwiftUI

/// Permission flow: wrapper for permission prompt or explanation (WP-E/F).
public struct PermissionFlowView<Content: View>: View {
    let title: String
    let explanation: String
    let content: () -> Content

    public init(title: String, explanation: String, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.explanation = explanation
        self.content = content
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(title)
                .font(.title2)
            Text(explanation)
                .font(.body)
                .foregroundColor(.secondary)
            content()
        }
        .padding()
    }
}
