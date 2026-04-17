//
// MainInputView.swift
// App
//
// Main shell — transcript, token meter, input bar, and ODR status.
//

import Combine
import SwiftUI
import TextInputCore
import TextInputUI
import UIKit

private let tokenCap = 32_768
private let warningThreshold = Int(Double(tokenCap) * 0.90)
private let resistanceThreshold = Int(Double(tokenCap) * 0.95)

// MARK: - Design tokens (mirrors landing page CSS variables)

private extension Color {
    /// Background — `#F5EBD3`
    static let bgBeige  = Color(red: 0.9608, green: 0.9176, blue: 0.8275)
    /// Card / editor surface — `#FEFCF6`
    static let bgCard   = Color(red: 0.9961, green: 0.9882, blue: 0.9647)
    /// Warm ink — `#1A1714`
    static let inkBlack = Color(red: 0.1020, green: 0.0902, blue: 0.0784)
    /// Muted warm brown — `#8B7355`
    static let muted    = Color(red: 0.5451, green: 0.4510, blue: 0.3333)
    /// Border — `rgba(26,23,20,0.10)`
    static let border   = Color.inkBlack.opacity(0.10)
}

// Dark-mode equivalents
private extension UIColor {
    static let bgDark = UIColor(red: 0.07, green: 0.07, blue: 0.07, alpha: 1)
}

// MARK: - Press-scale button style (Emil: scale 0.97 on active)

private struct ScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1.0)
            .animation(
                .spring(response: 0.16, dampingFraction: 0.7),
                value: configuration.isPressed
            )
    }
}

// MARK: - Liquid glass helper

extension View {
    /// Applies iOS 26 native glassEffect on supported OS; falls back to ultraThinMaterial.
    @ViewBuilder
    func liquidGlass(in shape: some Shape = RoundedRectangle(cornerRadius: 20),
                     tint: Color = .clear) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: shape)
        } else {
            self
                .background(tint.opacity(0.15).blendMode(.plusLighter), in: shape)
                .background(.ultraThinMaterial, in: shape)
                .overlay(shape.stroke(.white.opacity(0.25), lineWidth: 0.6))
        }
    }
}

// MARK: - Thinking lens mode

private enum LensMode: String, CaseIterable {
    case single = "Single"
    case double = "Double"
}

// MARK: - Main View

struct MainInputView: View {
    @StateObject private var model: MainInputViewModel
    @ObservedObject private var odrCoordinator: ODRCoordinator
    @EnvironmentObject private var massUserRuntime: MassUserRuntimeSignals
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion

    /// Restored across launches with the rest of the session.
    @AppStorage("mainLensMode") private var lensModeRaw: String = LensMode.single.rawValue
    private var lensMode: LensMode { LensMode(rawValue: lensModeRaw) ?? .single }

    @State private var isMicActive = false

    // Floating + pulse animation states
    @State private var floatY: CGFloat = 0
    @State private var glowScale: CGFloat = 1.0
    @State private var glowOpacity: Double = 0.55

    // Entry animation
    @State private var contentVisible = false
    @State private var sessionExportItem: SessionExportItem?
    @State private var confirmErasePersistedSession = false
    @State private var showSupportSheet = false

    @ScaledMetric(relativeTo: .largeTitle) private var meetTwinTitleSize: CGFloat = 34

    init(odrCoordinator: ODRCoordinator) {
        let haptics = CoreHapticsIntegration()
        let gemma = GemmaInferenceManager()
        let bridge = TextInputCoreController(tokenBudgetCap: tokenCap)
        let shim = GemmaGenerateShim(gemma)
        let orchestrator = ApplicationServiceOrchestrator(bridge: bridge, generateShim: shim)
        orchestrator.start()
        _model = StateObject(wrappedValue: MainInputViewModel(
            orchestrator: orchestrator,
            odrCoordinator: odrCoordinator,
            haptics: haptics,
            gemma: gemma
        ))
        self.odrCoordinator = odrCoordinator
    }

    // MARK: Body

    private var isActive: Bool { !model.messages.isEmpty || model.isGenerating }

    /// While the streaming assistant row is shown with empty text, inline dots replace the global typing pill.
    private var shouldHideGlobalTypingIndicator: Bool {
        guard let last = model.messages.last else { return false }
        return last.role == .assistant && last.isStreaming && last.content.isEmpty
    }

    var body: some View {
        ZStack {
            Color.cream.ignoresSafeArea()

            VStack(spacing: 0) {

                // ── Top nav ───────────────────────────────────────────
                topNavBar
                    .padding(.top, 8)

                deviceComfortBanners

                Spacer().frame(height: 18)

                // ── Greeting (hidden once a message is sent) ──────────
                if !isActive {
                    greetingSection
                        .opacity(contentVisible ? 1 : 0)
                        .offset(y: contentVisible ? 0 : 10)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }

                Spacer()

                // ── Orb (centered idle) or Orb-left + Response ────────
                if isActive {
                    activeOrbAndResponse
                        .transition(.opacity)
                } else {
                    orbSection
                        .opacity(contentVisible ? 1 : 0)
                        .scaleEffect(contentVisible ? 1 : 0.85)
                        .transition(.opacity)
                }

                Spacer()

                // ── Single / Double mode ──────────────────────────────
                lensModeSelector
                    .padding(.horizontal, 24)
                    .opacity(contentVisible ? 1 : 0)
                    .offset(y: contentVisible ? 0 : 8)

                Spacer().frame(height: 14)

                // ── Input pill ────────────────────────────────────────
                inputPill
                    .padding(.horizontal, 20)
                    .opacity(contentVisible ? 1 : 0)
                    .offset(y: contentVisible ? 0 : 10)

                Spacer().frame(height: 10)

                // ── Footer ────────────────────────────────────────────
                footerCaption
                    .opacity(contentVisible ? 1 : 0)
                    .padding(.bottom, 28)
            }
        }
        .animation(.spring(response: 0.52, dampingFraction: 0.82), value: isActive)
        .sheet(item: $sessionExportItem) { item in
            ShareSheet(activityItems: [item.url])
                .onDisappear {
                    try? FileManager.default.removeItem(at: item.url)
                }
        }
        .confirmationDialog(
            "Erase saved chat and draft from this device?",
            isPresented: $confirmErasePersistedSession,
            titleVisibility: .visible
        ) {
            Button("Erase local session", role: .destructive) {
                withAnimation(.spring(response: 0.52, dampingFraction: 0.82)) {
                    model.startNewChat()
                    isMicActive = false
                }
            }
            Button("Cancel", role: .cancel) {}
        }
        .sheet(isPresented: $showSupportSheet) {
            UserInitiatedSupportSheet()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                model.persistSessionNow()
            }
            if phase == .active {
                Task { await odrCoordinator.retryIfNetworkRecoveredAfterFailure() }
            }
        }
        .onChange(of: odrCoordinator.isNetworkPathSatisfied) { _, satisfied in
            if satisfied {
                Task { await odrCoordinator.retryIfNetworkRecoveredAfterFailure() }
            }
        }
        .onChange(of: model.messages.count) { _, _ in
            model.schedulePersistSession()
        }
        .onAppear {
            Task { await odrCoordinator.loadResourcesIfNeeded() }
            model.loadGemma()
            startOrbAnimation()
            if !model.messages.isEmpty {
                contentVisible = true
            } else {
                withAnimation(.spring(response: 0.55, dampingFraction: 0.82).delay(0.12)) {
                    contentVisible = true
                }
            }
        }
    }

    // MARK: ── Device comfort + ODR (mass users) ───────────────────

    @ViewBuilder
    private var deviceComfortBanners: some View {
        VStack(alignment: .leading, spacing: 10) {
            memoryPressureBanner
            gemmaOnDeviceModelBanner
            odrStatusBanner
        }
        .padding(.horizontal, 24)
    }

    @ViewBuilder
    private var gemmaOnDeviceModelBanner: some View {
        switch model.gemmaLoadState {
        case .notLoaded, .ready:
            EmptyView()
        case .loading:
            HStack(alignment: .center, spacing: 10) {
                ProgressView()
                    .controlSize(.small)
                Text("Loading on-device model…")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.inkDark)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.cardSurface, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.inkDark.opacity(0.08), lineWidth: 1))
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text("Loading on-device model"))
        case .failed(let message):
            VStack(alignment: .leading, spacing: 10) {
                Text(message)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.inkDark)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Retry load") {
                    model.loadGemma()
                }
                .font(.caption.weight(.semibold))
                .buttonStyle(.borderedProminent)
                .tint(Color.terra)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.cardSurface, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.terra.opacity(0.4), lineWidth: 1))
            .accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder
    private var memoryPressureBanner: some View {
        if massUserRuntime.receivedMemoryWarning {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: "memorychip")
                    .foregroundStyle(Color.terra)
                    .accessibilityHidden(true)
                Text(String(localized: "device.memory.warning"))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.inkDark)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                Button(String(localized: "device.memory.dismiss")) {
                    massUserRuntime.acknowledgeMemoryWarningForUI()
                }
                .font(.caption.weight(.semibold))
                .buttonStyle(.bordered)
            }
            .padding(12)
            .background(Color.cardSurface, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.terra.opacity(0.35), lineWidth: 1))
            .accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder
    private var odrStatusBanner: some View {
        switch odrCoordinator.downloadState {
        case .downloaded:
            EmptyView()
        case .notDownloaded:
            if odrCoordinator.isExpensiveOrConstrainedNetwork {
                odrWifiRecommendedRow
            } else {
                EmptyView()
            }
        case .downloading(let progress):
            VStack(alignment: .leading, spacing: 8) {
                if odrCoordinator.isExpensiveOrConstrainedNetwork {
                    Text(String(localized: "odr.wifi.recommended"))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.inkMuted)
                }
                ProgressView(value: progress, total: 1.0)
                    .tint(Color.terra)
                Text(String(localized: "odr.downloading"))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.inkDark)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.cardSurface, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.inkDark.opacity(0.08), lineWidth: 1))
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text(String(localized: "odr.downloading")))
        case .failed(let message):
            VStack(alignment: .leading, spacing: 10) {
                Text(message)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.inkDark)
                    .fixedSize(horizontal: false, vertical: true)
                Button(String(localized: "odr.retry.button")) {
                    Task { await odrCoordinator.startDownload() }
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.terra)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.cardSurface, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.terra.opacity(0.4), lineWidth: 1))
            .accessibilityElement(children: .combine)
        }
    }

    private var odrWifiRecommendedRow: some View {
        HStack(alignment: .center, spacing: 8) {
            Image(systemName: "wifi")
                .foregroundStyle(Color.inkMuted)
                .accessibilityHidden(true)
            Text(String(localized: "odr.wifi.recommended"))
                .font(.caption.weight(.medium))
                .foregroundStyle(Color.inkMuted)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.cardSurface, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.inkDark.opacity(0.08), lineWidth: 1))
    }

    // MARK: ── Top nav ─────────────────────────────────────────────

    private var topNavBar: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text("lillup")
                    .font(.serifItalic(18))
                    .foregroundStyle(Color.inkDark)
                Text(String(localized: "main.tagline"))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.inkMuted)
                    .contextMenu {
                        Button {
                            do {
                                sessionExportItem = SessionExportItem(
                                    url: try model.buildSessionExportFileURL()
                                )
                            } catch {
                                // Best-effort export; no alert surface for now.
                            }
                        } label: {
                            Label("Export session JSON…", systemImage: "square.and.arrow.up")
                        }
                        Button(role: .destructive) {
                            confirmErasePersistedSession = true
                        } label: {
                            Label("Erase local session…", systemImage: "trash")
                        }
                    }
            }
            Spacer(minLength: 12)
            Menu {
                Button {
                    showSupportSheet = true
                } label: {
                    Label(String(localized: "support.report.title"), systemImage: "envelope.open")
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(Color.inkDark)
                    .frame(width: 36, height: 36)
                    .background(Color.cardSurface, in: Circle())
                    .overlay(Circle().stroke(Color.inkDark.opacity(0.08), lineWidth: 1))
            }
            .accessibilityLabel(String(localized: "support.menu.accessibility"))

            newChatButton
                .padding(.top, 2)
        }
        .padding(.horizontal, 24)
    }

    private var newChatButton: some View {
        Button {
            withAnimation(.spring(response: 0.52, dampingFraction: 0.82)) {
                model.startNewChat()
                isMicActive = false
            }
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Color.inkDark)
                .frame(width: 36, height: 36)
                .background(Color.cardSurface, in: Circle())
                .overlay(Circle().stroke(Color.inkDark.opacity(0.08), lineWidth: 1))
        }
        .buttonStyle(ScaleButtonStyle())
        .accessibilityLabel("New chat")
    }

    // MARK: ── Greeting ────────────────────────────────────────────

    private var greeting: String {
        let h = Calendar.current.component(.hour, from: Date())
        switch h {
        case 5..<12:  return String(localized: "main.greeting.morning")
        case 12..<17: return String(localized: "main.greeting.afternoon")
        default:       return String(localized: "main.greeting.evening")
        }
    }

    private var greetingSection: some View {
        VStack(spacing: 6) {
            Text(greeting)
                .font(.serifItalic(15))
                .foregroundStyle(Color.inkMuted)

            Text(String(localized: "main.title.meet_twin"))
                .font(.serifBold(meetTwinTitleSize))
                .foregroundStyle(Color.inkDark)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .minimumScaleFactor(0.75)
        }
        .padding(.horizontal, 24)
    }

    // MARK: ── Animated orb ────────────────────────────────────────

    private var orbSection: some View {
        ZStack {
            // Outer soft glow bloom
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color.terra.opacity(0.30),
                            Color.terra.opacity(0.10),
                            Color.clear,
                        ],
                        center: .center,
                        startRadius: 30,
                        endRadius: 130
                    )
                )
                .frame(width: 260, height: 260)
                .scaleEffect(glowScale)
                .opacity(glowOpacity)
                .blur(radius: 18)

            // Inner tight glow
            Circle()
                .fill(Color.terra.opacity(0.20))
                .frame(width: 150, height: 150)
                .blur(radius: 28)

            // The sphere itself
            LillupSphere(size: 110)
        }
        .offset(y: floatY)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "main.orb.accessibility.idle"))
    }

    // MARK: ── Active layout: small orb left + scrolling chat right ──

    private var activeOrbAndResponse: some View {
        HStack(alignment: .top, spacing: 14) {

            // ── Small floating orb pinned top-left ────────────────
            ZStack {
                Circle()
                    .fill(Color.terra.opacity(0.30))
                    .frame(width: 80, height: 80)
                    .blur(radius: 12)
                    .scaleEffect(glowScale)
                    .opacity(glowOpacity)

                LillupSphere(size: 48)
            }
            .offset(y: floatY)
            .padding(.top, 4)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(String(localized: "main.orb.accessibility.active"))

            // ── Scrollable conversation (ChatGPT / Claude style) ──
            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(alignment: .leading, spacing: 14) {

                        ForEach(model.messages) { msg in
                            if msg.role == .user {
                                // User message — muted capsule pill
                                Text(msg.content)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(Color.inkMuted)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(Color.cardSurface, in: Capsule())
                                    .id(msg.id)
                            } else if msg.role == .assistant {
                                if msg.isStreaming, msg.content.isEmpty {
                                    ThreeDotsIndicator()
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .id(msg.id)
                                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                                } else if !msg.content.isEmpty {
                                    Text(msg.content)
                                        .font(.system(size: 15))
                                        .foregroundStyle(Color.inkDark)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .id(msg.id)
                                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                                }
                            }
                        }

                        // Thinking indicator when generating but no streaming placeholder row yet
                        if model.isGenerating, !shouldHideGlobalTypingIndicator {
                            ThreeDotsIndicator()
                                .id("thinking")
                                .transition(.opacity)
                        }

                        Color.clear.frame(height: 1).id("bottom")
                    }
                    .animation(.easeOut(duration: 0.25), value: model.messages.count)
                    .animation(.easeOut(duration: 0.2), value: model.isGenerating)
                    .animation(.easeOut(duration: 0.18), value: model.assistantStreamScrollTick)
                }
                .frame(maxHeight: 300)
                .onChange(of: model.messages.count) { _, _ in
                    withAnimation(.easeOut(duration: 0.3)) {
                        proxy.scrollTo("bottom", anchor: .bottom)
                    }
                }
                .onChange(of: model.isGenerating) { _, _ in
                    withAnimation(.easeOut(duration: 0.3)) {
                        proxy.scrollTo("bottom", anchor: .bottom)
                    }
                }
                .onChange(of: model.assistantStreamScrollTick) { _, _ in
                    withAnimation(.easeOut(duration: 0.22)) {
                        proxy.scrollTo("bottom", anchor: .bottom)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func startOrbAnimation() {
        let reduceMotion = accessibilityReduceMotion || massUserRuntime.shouldReduceDecorativeMotion
        if reduceMotion {
            floatY = 0
            glowScale = 1.04
            withAnimation(.easeInOut(duration: 3.4).repeatForever(autoreverses: true)) {
                glowOpacity = 0.62
            }
            return
        }
        // Float up/down
        withAnimation(
            .easeInOut(duration: 2.8)
            .repeatForever(autoreverses: true)
        ) {
            floatY = -14
        }
        // Glow breathe
        withAnimation(
            .easeInOut(duration: 3.2)
            .repeatForever(autoreverses: true)
        ) {
            glowScale   = 1.12
            glowOpacity = 0.75
        }
    }

    // MARK: ── Single / Double mode ────────────────────────────────

    private var lensModeSelector: some View {
        VStack(spacing: 10) {
            // Label only appears while mic is open
            if isMicActive {
                Text(String(localized: "main.listening"))
                    .font(.caption.weight(.semibold))
                    .tracking(1.2)
                    .foregroundStyle(Color.inkMuted)
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
            }

            HStack(spacing: 0) {
                ForEach(LensMode.allCases, id: \.self) { mode in
                    Button {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                            lensModeRaw = mode.rawValue
                        }
                    } label: {
                        Text(mode.rawValue)
                            .font(.system(size: 15, weight: lensMode == mode ? .semibold : .regular))
                            .foregroundStyle(lensMode == mode ? Color.inkDark : Color.inkMuted)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(lensMode == mode ? Color.white : Color.clear)
                                    .shadow(
                                        color: lensMode == mode ? .black.opacity(0.07) : .clear,
                                        radius: 4, y: 2
                                    )
                            )
                    }
                    .buttonStyle(ScaleButtonStyle())
                    .accessibilityLabel(
                        mode == .single
                        ? String(localized: "lens.mode.single")
                        : String(localized: "lens.mode.double")
                    )
                }
            }
            .padding(4)
            .background(Color.cardSurface, in: RoundedRectangle(cornerRadius: 14))
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: isMicActive)
    }

    // MARK: ── Input pill ──────────────────────────────────────────

    private var isSendDisabled: Bool {
        model.isLocked || !model.canSend || model.isGenerating
    }

    private var inputPill: some View {
        HStack(spacing: 0) {
            // Plus button
            Button {
                // future: attach files
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Color.inkMuted)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(ScaleButtonStyle())
            .accessibilityLabel(String(localized: "main.accessibility.plus"))

            // Text field
            TextField("", text: $model.inputText)
                .font(.body)
                .foregroundStyle(Color.inkDark)
                .accessibilityLabel(String(localized: "main.input.placeholder"))
                .placeholder(when: model.inputText.isEmpty) {
                    Text(String(localized: "main.input.placeholder"))
                        .foregroundStyle(Color.inkMuted.opacity(0.65))
                        .font(.body)
                }
                .onSubmit { if !isSendDisabled { model.send() } }
                .onChange(of: model.inputText) { _, newValue in
                    model.scheduleDebouncedProcessInput()
                    model.schedulePersistSession()
                    if !newValue.isEmpty && isMicActive {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.75)) {
                            isMicActive = false
                        }
                    }
                }
                .disabled(model.isLocked)

            // Mic / Send button — toggles listening state or sends when text present
            Button {
                if model.inputText.isEmpty {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.75)) {
                        isMicActive.toggle()
                    }
                } else {
                    model.send()
                }
            } label: {
                Image(systemName: model.inputText.isEmpty
                      ? (isMicActive ? "mic.fill" : "mic")
                      : "arrow.up")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(
                        isMicActive ? Color.terra
                        : (model.inputText.isEmpty ? Color.inkMuted : Color.terra)
                    )
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(ScaleButtonStyle())
            .disabled(!model.inputText.isEmpty && isSendDisabled)
            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: model.inputText.isEmpty)
            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isMicActive)
            .accessibilityLabel(
                model.inputText.isEmpty
                ? (isMicActive
                   ? String(localized: "main.accessibility.mic.stop")
                   : String(localized: "main.accessibility.mic.start"))
                : String(localized: "main.accessibility.send")
            )
        }
        .padding(.horizontal, 6)
        .background(
            Capsule()
                .fill(Color.cardSurface)
                .shadow(color: .black.opacity(0.06), radius: 12, y: 4)
        )
        .overlay(
            Capsule()
                .stroke(Color.inkDark.opacity(0.08), lineWidth: 1)
        )
    }

    // MARK: ── Footer caption ──────────────────────────────────────

    private var footerCaption: some View {
        Text(String(localized: "main.footer"))
            .font(.serifItalic(13))
            .foregroundStyle(Color.inkMuted.opacity(0.75))
            .minimumScaleFactor(0.85)
    }
}

// MARK: - TextField placeholder helper

private extension View {
    @ViewBuilder
    func placeholder<Content: View>(
        when shouldShow: Bool,
        @ViewBuilder placeholder: () -> Content
    ) -> some View {
        ZStack(alignment: .leading) {
            if shouldShow { placeholder() }
            self
        }
    }
}

// MARK: - Bubble shape (kept for potential reuse)

private struct BubbleShape: Shape {
    let isUser: Bool
    private let r: CGFloat = 18

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let tl = isUser ? r : 4
        let tr = isUser ? 4 : r
        p.move(to: CGPoint(x: rect.minX + tl, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - tr, y: rect.minY))
        p.addArc(center: CGPoint(x: rect.maxX - tr, y: rect.minY + tr),
                 radius: tr, startAngle: .degrees(-90), endAngle: .degrees(0), clockwise: false)
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
        p.addArc(center: CGPoint(x: rect.maxX - r, y: rect.maxY - r),
                 radius: r, startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
        p.addLine(to: CGPoint(x: rect.minX + r, y: rect.maxY))
        p.addArc(center: CGPoint(x: rect.minX + r, y: rect.maxY - r),
                 radius: r, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + tl))
        p.addArc(center: CGPoint(x: rect.minX + tl, y: rect.minY + tl),
                 radius: tl, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        p.closeSubpath()
        return p
    }
}

// MARK: - Three-dot typing indicator

private struct ThreeDotsIndicator: View {
    @State private var phase = 0
    @State private var timer: Timer?

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<3, id: \.self) { i in
                Circle()
                    .frame(width: 8, height: 8)
                    .foregroundStyle(Color.secondary)
                    .scaleEffect(phase == i ? 1.35 : 0.75)
                    .opacity(phase == i ? 1.0 : 0.4)
                    .animation(.easeInOut(duration: 0.35), value: phase)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Color(.systemGray5), in: Capsule())
        .onAppear {
            timer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { _ in
                phase = (phase + 1) % 3
            }
        }
        .onDisappear {
            timer?.invalidate()
            timer = nil
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(String(localized: "main.thinking.accessibility"))
    }
}

// MARK: - Session export (privacy)

private struct SessionExportItem: Identifiable {
    let id = UUID()
    let url: URL
}

private struct ShareSheet: UIViewControllerRepresentable {
    var activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - ViewModel

/// Shared between `@Sendable` inference callbacks so the streaming assistant row can be updated in place.
private final class StreamingAssistantAnchor: @unchecked Sendable {
    var id: UUID?
}

final class MainInputViewModel: ObservableObject {
    private let orchestrator: ApplicationServiceOrchestrator
    private let odrCoordinator: ODRCoordinator?
    private let haptics: CoreHapticsIntegration
    let gemma: GemmaInferenceManager
    private var gemmaCancellable: AnyCancellable?
    private var stateStreamTask: Task<Void, Never>?

    @Published var inputText: String = ""
    @Published var tokenCount: Int = 0
    @Published var isLocked: Bool = false
    @Published var canSend: Bool = false
    @Published var showBlockModal: Bool = false
    @Published var blockMessage: String = ""
    @Published var showAtCapModal: Bool = false

    @Published private(set) var messages: [ChatMessage] = []
    @Published private(set) var isGenerating: Bool = false
    /// Increments when the last assistant message’s text changes so the transcript scrolls during streaming.
    @Published private(set) var assistantStreamScrollTick: Int = 0

    /// Bumped on each send and on new chat so stale inference callbacks are ignored.
    private var chatGeneration = UUID()

    private var didPlayWarningThisSession = false
    private var didPlayResistanceThisSession = false
    private var debouncedProcessTask: Task<Void, Never>?
    private var persistSessionTask: Task<Void, Never>?
    /// Tokens already “on the meter” from prior sends (persisted). `budgetOk(n)` from `TextInputCoreController`
    /// is **draft-only** token estimate; display uses `sentContextTokens + n`. Values on disk may not match a
    /// future literal tokenizer or full-prompt accounting until a recount API exists—after restore we always
    /// baseline the UI from this field, then `processInput` refines the draft portion.
    private var sentContextTokens: Int = 0

    var gemmaLoadState: GemmaInferenceManager.LoadState { gemma.loadState }

    init(orchestrator: ApplicationServiceOrchestrator,
         odrCoordinator: ODRCoordinator? = nil,
         haptics: CoreHapticsIntegration,
         gemma: GemmaInferenceManager) {
        self.orchestrator = orchestrator
        self.odrCoordinator = odrCoordinator
        self.haptics = haptics
        self.gemma = gemma

        // Re-publish Gemma state changes so the view updates
        gemmaCancellable = gemma.objectWillChange.sink { [weak self] in
            self?.objectWillChange.send()
        }
        stateStreamTask = Task { [weak self] in
            guard let self else { return }
            for await state in self.orchestrator.stateStream {
                await MainActor.run { [weak self] in self?.update(from: state) }
            }
        }

        restoreFromDisk()
    }

    deinit {
        stateStreamTask?.cancel()
        persistSessionTask?.cancel()
    }

    func loadGemma() {
        gemma.loadIfNeeded()
    }

    // MARK: Session persistence

    func schedulePersistSession() {
        persistSessionTask?.cancel()
        persistSessionTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled, let self else { return }
            self.persistSessionNow()
        }
    }

    func persistSessionNow() {
        MainSessionPersistence.save(currentSessionSnapshot())
    }

    /// Writes pretty JSON to a temp file for the system share sheet (long-press “Local · Private by design”).
    func buildSessionExportFileURL() throws -> URL {
        let data = try MainSessionPersistence.encodeForExport(currentSessionSnapshot())
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("lillup-session-\(stamp).json")
        try data.write(to: url, options: .atomic)
        return url
    }

    private func currentSessionSnapshot() -> MainSessionPersistence.Snapshot {
        let lines: [MainSessionPersistence.Line] = messages.map { msg in
            let role: String = msg.role == .user ? "user" : "assistant"
            return MainSessionPersistence.Line(role: role, content: msg.content)
        }
        return MainSessionPersistence.Snapshot(
            messages: lines,
            inputDraft: inputText,
            sentContextTokens: sentContextTokens
        )
    }

    private func restoreFromDisk() {
        guard let snap = MainSessionPersistence.load() else { return }

        var restored: [ChatMessage] = []
        restored.reserveCapacity(snap.messages.count)
        for line in snap.messages {
            switch line.role {
            case "user":
                restored.append(ChatMessage(role: .user, content: line.content))
            case "assistant":
                restored.append(ChatMessage(role: .assistant, content: line.content))
            default:
                break
            }
        }
        messages = restored
        inputText = snap.inputDraft
        sentContextTokens = snap.sentContextTokens
        isGenerating = false
        chatGeneration = UUID()
        showBlockModal = false
        showAtCapModal = false
        blockMessage = ""

        // Baseline the meter from persisted committed total so we never flash `0` while the bridge catches up.
        tokenCount = sentContextTokens

        let draft = inputText
        rehydrateOrchestratorAfterRestore(draft: draft)
    }

    private func rehydrateOrchestratorAfterRestore(draft: String) {
        Task { [weak self] in
            guard let self else { return }
            await self.orchestrator.reset()
            if !draft.isEmpty {
                await self.orchestrator.processInput(draft)
            }
        }
    }

    // MARK: Input pipeline

    private func update(from state: InputState) {
        switch state {
        case .idle:
            tokenCount = sentContextTokens
            isLocked = false
            canSend = false
            didPlayWarningThisSession = sentContextTokens >= warningThreshold
            didPlayResistanceThisSession = sentContextTokens >= resistanceThreshold
        case .budgetOk(let n):
            tokenCount = sentContextTokens + n
            isLocked = false
            canSend = true
            if n >= resistanceThreshold, !didPlayResistanceThisSession {
                haptics.playResistanceAt95()
                didPlayResistanceThisSession = true
            }
            if n >= warningThreshold, !didPlayWarningThisSession {
                haptics.playWarningPulse()
                didPlayWarningThisSession = true
            }
        case .atCap, .overCap:
            haptics.playRubberbandAtLock()
            isLocked = true
            canSend = false
            showAtCapModal = true
        case .safetyBlocked:
            showBlockModal = true
            blockMessage = "This content was blocked by the safety filter."
        case .readyToSend:
            canSend = true
        default:
            break
        }
    }

    func scheduleDebouncedProcessInput() {
        debouncedProcessTask?.cancel()
        debouncedProcessTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 100_000_000)
            guard !Task.isCancelled else { return }
            if inputText.isEmpty {
                Task { await orchestrator.reset() }
            } else {
                processInput()
            }
        }
    }

    func processInput() {
        guard !inputText.isEmpty else { return }
        Task { await orchestrator.processInput(inputText) }
    }

    // MARK: Send + Gemma inference

    func send() {
        let text = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        let gen = UUID()
        chatGeneration = gen

        let previousSent = sentContextTokens
        let previousTokenDisplay = tokenCount

        sentContextTokens = tokenCount
        inputText = ""

        let userMsg = ChatMessage(role: .user, content: text)
        messages.append(userMsg)
        isGenerating = true

        let prompt = gemma.buildPrompt(from: messages)
        let streamingAnchor = StreamingAssistantAnchor()

        Task { [weak self] in
            guard let self else { return }
            let outcome = await self.orchestrator.prepareForSend(userMessage: text, llmPrompt: prompt)
            switch outcome {
            case .ready:
                await self.orchestrator.dispatch(
                    prompt: prompt,
                    onGenerationBegan: { [weak self] in
                        guard let self, self.chatGeneration == gen else { return }
                        let bubble = ChatMessage(role: .assistant, content: "", isStreaming: true)
                        streamingAnchor.id = bubble.id
                        self.messages.append(bubble)
                        self.schedulePersistSession()
                    },
                    onToken: { [weak self] partial in
                        guard let self, self.chatGeneration == gen, !partial.isEmpty else { return }
                        guard let id = streamingAnchor.id,
                              let idx = self.messages.firstIndex(where: { $0.id == id }) else { return }
                        var copy = self.messages
                        copy[idx].content = partial
                        self.messages = copy
                        self.assistantStreamScrollTick &+= 1
                        self.schedulePersistSession()
                    },
                    onError: { [weak self] message in
                        guard let self, self.chatGeneration == gen else { return }
                        let failureText = Self.formattedInferenceFailure(message)
                        if let id = streamingAnchor.id,
                           let idx = self.messages.firstIndex(where: { $0.id == id }) {
                            var copy = self.messages
                            copy[idx].content = failureText
                            copy[idx].isStreaming = false
                            self.messages = copy
                        } else {
                            self.messages.append(ChatMessage(role: .assistant, content: failureText))
                        }
                        self.schedulePersistSession()
                    },
                    onUnableToStart: { [weak self] reason in
                        guard let self, self.chatGeneration == gen else { return }
                        self.isGenerating = false
                        self.messages.append(
                            ChatMessage(role: .assistant, content: Self.formattedInferenceFailure(reason))
                        )
                        self.schedulePersistSession()
                    },
                    onComplete: { [weak self] in
                        guard let self, self.chatGeneration == gen else { return }
                        if let id = streamingAnchor.id,
                           let idx = self.messages.firstIndex(where: { $0.id == id }) {
                            var copy = self.messages
                            copy[idx].isStreaming = false
                            if copy[idx].content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                copy[idx].content = "No reply was generated."
                            }
                            self.messages = copy
                        }
                        self.isGenerating = false
                        self.schedulePersistSession()
                    }
                )
                await MainActor.run { [weak self] in
                    guard let self, self.chatGeneration == gen else { return }
                    self.schedulePersistSession()
                }
            case .rejected:
                await MainActor.run { [weak self] in
                    self?.rollbackAfterFailedPrepare(
                        userMessageId: userMsg.id,
                        restoredDraft: text,
                        previousSent: previousSent,
                        previousTokenDisplay: previousTokenDisplay,
                        generation: gen
                    )
                }
            }
        }
    }

    private static func formattedInferenceFailure(_ detail: String) -> String {
        let trimmed = detail.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "Something went wrong while generating a reply." }
        return "Couldn’t complete the reply.\n\n\(trimmed)"
    }

    @MainActor
    private func rollbackAfterFailedPrepare(
        userMessageId: UUID,
        restoredDraft: String,
        previousSent: Int,
        previousTokenDisplay: Int,
        generation: UUID
    ) {
        guard chatGeneration == generation else { return }
        messages.removeAll { $0.id == userMessageId }
        inputText = restoredDraft
        sentContextTokens = previousSent
        tokenCount = previousTokenDisplay
        isGenerating = false
        chatGeneration = UUID()
        Task { await orchestrator.reset() }
        if !inputText.isEmpty {
            processInput()
        }
    }

    /// Clears the thread and returns to the idle orb layout. In-flight replies are ignored.
    @MainActor
    func startNewChat() {
        persistSessionTask?.cancel()
        MainSessionPersistence.clear()
        chatGeneration = UUID()
        gemma.beginNewSession()
        messages = []
        assistantStreamScrollTick = 0
        isGenerating = false
        inputText = ""
        sentContextTokens = 0
        tokenCount = 0
        isLocked = false
        canSend = false
        didPlayWarningThisSession = false
        didPlayResistanceThisSession = false
        Task { await orchestrator.reset() }
    }

    func dismissBlockModal() { showBlockModal = false }
    func dismissAtCapModal() { showAtCapModal = false }
}
