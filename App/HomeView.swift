//
// HomeView.swift
// App
//
// Home screen — "Share something to think with."
// Shows the 2×2 input modality grid. Only "Type it" is functional —
// tapping it navigates to MainInputView.
//

import SwiftUI

// MARK: - Input modality model

private struct InputTile: Identifiable {
    let id: String
    let systemImage: String
    let title: String
    let subtitle: String
    let isEnabled: Bool
}

private let inputTiles: [InputTile] = [
    InputTile(id: "type",   systemImage: "square.and.pencil", title: "Type it",    subtitle: "Write or paste",  isEnabled: true),
    InputTile(id: "speak",  systemImage: "mic",               title: "Speak it",   subtitle: "Say it aloud",    isEnabled: false),
    InputTile(id: "upload", systemImage: "doc",               title: "Upload it",  subtitle: "Any document",    isEnabled: false),
    InputTile(id: "show",   systemImage: "photo",             title: "Show it",    subtitle: "Photo · Camera",  isEnabled: false),
]

// MARK: - View

struct HomeView: View {
    let thinkingMode: ThinkingMode
    let onBack: () -> Void
    let onTypeIt: () -> Void              // navigates to MainInputView

    @State private var selectedTile: String? = nil
    @State private var contentVisible = false

    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        ZStack {
            Color.cream.ignoresSafeArea()

            VStack(spacing: 0) {
                // ── Top bar ───────────────────────────────────
                topBar

                // ── Heading ───────────────────────────────────
                headingSection

                Spacer().frame(height: 28)

                // ── Input grid ────────────────────────────────
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(Array(inputTiles.enumerated()), id: \.element.id) { idx, tile in
                        InputTileView(
                            tile: tile,
                            isSelected: selectedTile == tile.id,
                            onTap: {
                                guard tile.isEnabled else { return }
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.75)) {
                                    selectedTile = tile.id
                                }
                            }
                        )
                        .opacity(contentVisible ? 1 : 0)
                        .offset(y: contentVisible ? 0 : 10)
                        .animation(
                            .spring(response: 0.45, dampingFraction: 0.82)
                                .delay(Double(idx) * 0.06),
                            value: contentVisible
                        )
                    }
                }
                .padding(.horizontal, 24)

                Spacer().frame(height: 28)

                // ── CTA ───────────────────────────────────────
                DarkPillButton(
                    title: "Let's think",
                    isEnabled: selectedTile == "type"
                ) {
                    if selectedTile == "type" { onTypeIt() }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 40)
                .opacity(contentVisible ? 1 : 0)
                .offset(y: contentVisible ? 0 : 12)

                Spacer(minLength: 0)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.50, dampingFraction: 0.82).delay(0.1)) {
                contentVisible = true
            }
        }
    }

    // MARK: Sub-views

    private var topBar: some View {
        ZStack {
            // Back arrow
            HStack {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Color.inkDark)
                }
                Spacer()
            }
            .padding(.horizontal, 24)

            // Centre: wordmark + sphere + dots
            VStack(spacing: 8) {
                Text("lillup")
                    .font(.serifItalic(15))
                    .foregroundStyle(Color.inkMuted)
                LillupSphere(size: 44)
                LillupStepDots(total: 3, current: 2)
            }
        }
        .padding(.top, 16)
        .padding(.bottom, 20)
    }

    private var headingSection: some View {
        Group {
            Text("Share something\n")
                .font(.serifBold(30))
                .foregroundStyle(Color.inkDark)
            +
            Text("to think with.")
                .font(.serifItalic(30))
                .foregroundStyle(Color.inkDark)
        }
        .lineSpacing(2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 24)
        .opacity(contentVisible ? 1 : 0)
        .offset(y: contentVisible ? 0 : 10)
    }
}

// MARK: - Input tile card

private struct InputTileView: View {
    let tile: InputTile
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 10) {
                // Icon
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(isSelected ? Color.terra.opacity(0.18) : Color.cardSurface)
                        .frame(width: 40, height: 40)
                    Image(systemName: tile.systemImage)
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(
                            isSelected ? Color.terra : (tile.isEnabled ? Color.inkMuted : Color.inkMuted.opacity(0.4))
                        )
                }

                // Labels
                Text(tile.title)
                    .font(.system(size: 15, weight: .bold, design: .serif))
                    .foregroundStyle(tile.isEnabled ? Color.inkDark : Color.inkMuted.opacity(0.5))

                Text(tile.subtitle)
                    .font(.serifItalic(12))
                    .foregroundStyle(tile.isEnabled ? Color.inkMuted : Color.inkMuted.opacity(0.4))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(isSelected ? Color.selectedTint : Color.cardSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(
                        isSelected ? Color.borderSelected : Color.borderSubtle,
                        lineWidth: isSelected ? 1.5 : 1
                    )
            )
        }
        .disabled(!tile.isEnabled)
        .buttonStyle(ScalePress())
    }
}
