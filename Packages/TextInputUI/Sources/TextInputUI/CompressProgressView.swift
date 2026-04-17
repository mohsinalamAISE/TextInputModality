//
// CompressProgressView.swift
// TextInputUI
//
// On-demand download / compression progress.
//

import SwiftUI

/// Compress progress: shows ODR or compression progress (WP-E/F).
public struct CompressProgressView: View {
    let progress: Double
    let message: String

    public init(progress: Double, message: String = "Downloading…") {
        self.progress = progress
        self.message = message
    }

    public var body: some View {
        VStack(spacing: 12) {
            ProgressView(value: progress)
                .progressViewStyle(.linear)
            Text(message)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding()
    }
}
