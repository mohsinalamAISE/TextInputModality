//
// ODRCoordinator.swift
// App
//
// Wires on-demand resource delivery (primary + fallback) to the UI.
// Mass-user QA: network path (airplane / first launch offline), classified failures, retry.
//

import Foundation
import Network
import ODRManager

/// Download state for UI — @Published so SwiftUI always re-renders correctly.
public enum ODRDownloadState: Equatable {
    case notDownloaded
    case downloading(Double)   // 0.0...1.0
    case downloaded
    case failed(String)
}

/// Coordinates ODR primary delivery and fallback; exposes progress and degraded state for UI.
@MainActor
public final class ODRCoordinator: ObservableObject {

    /// Single source of truth for download UI — @Published so view always updates.
    @Published public private(set) var downloadState: ODRDownloadState = .notDownloaded

    /// Whether the device has a satisfied network path (Wi‑Fi or cellular). Used for offline-first messaging.
    @Published public private(set) var isNetworkPathSatisfied: Bool = true

    /// Cellular / hotspot / constrained — useful for “Wi‑Fi recommended” copy for large ODR.
    @Published public private(set) var isExpensiveOrConstrainedNetwork: Bool = false

    /// Last classified failure for retry heuristics (not shown to VoiceOver as raw debug).
    @Published public private(set) var lastFailureReason: ODRResourceAccessFailure.Reason?

    public nonisolated static let defaultODRTags: Set<String> = ["tokenizer"]

    private let primary: ODRPrimaryDeliveryManager
    private let fallback: ODRFallbackDeliveryManager
    private let pathMonitor = NWPathMonitor()
    private let pathQueue = DispatchQueue(label: "app.odr.path")
    private var loadInFlight = false

    /// Convenience for gate checks.
    public var isResourceAvailable: Bool {
        if case .downloaded = downloadState { return true }
        return false
    }

    /// Wi‑Fi-only message for UI when delivery is degraded.
    public var wifiOnlyMessage: String {
        ODRFallbackDeliveryManager.wifiOnlyMessage
    }

    public init(tags: Set<String> = defaultODRTags, manifest: ODRManifest? = nil) {
        self.primary = ODRPrimaryDeliveryManager(tags: tags, manifest: manifest)
        self.fallback = ODRFallbackDeliveryManager()

        primary.setProgressHandler { [weak self] value in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if case .downloading = self.downloadState {
                    self.downloadState = .downloading(value)
                }
            }
        }

        pathMonitor.pathUpdateHandler = { [weak self] path in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.applyPath(path)
            }
        }
        pathMonitor.start(queue: pathQueue)
        applyPath(pathMonitor.currentPath)
    }

    private func applyPath(_ path: NWPath) {
        isNetworkPathSatisfied = path.status == .satisfied
        isExpensiveOrConstrainedNetwork = path.isExpensive || path.isConstrained
    }

    deinit {
        pathMonitor.cancel()
    }

    /// Auto-start on first entry while state is `.notDownloaded` only (does not re-drive after `.failed`; use retry helpers).
    public func loadResourcesIfNeeded() async {
        guard !isResourceAvailable else { return }
        if case .downloading = downloadState { return }
        if case .failed = downloadState { return }
        guard case .notDownloaded = downloadState else { return }
        await performLoad(isUserInitiated: false)
    }

    /// User-triggered download or retry from any non-success state.
    public func startDownload() async {
        #if DEBUG
        print("[ODR] startDownload() called")
        #endif
        guard !isResourceAvailable else { return }
        if case .downloading = downloadState { return }
        await performLoad(isUserInitiated: true)
    }

    /// Call when connectivity returns after a network-class ODR failure (e.g. airplane mode off).
    public func retryIfNetworkRecoveredAfterFailure() async {
        guard case .failed = downloadState else { return }
        guard lastFailureReason == .likelyNetworkUnavailable else { return }
        guard isNetworkPathSatisfied else { return }
        await performLoad(isUserInitiated: false)
    }

    private func performLoad(isUserInitiated: Bool) async {
        guard !loadInFlight else { return }

        // If `tokenizer.model` is in the main app bundle (not ODR-only), skip `NSBundleResourceRequest`.
        // This avoids permanent “Resources could not be loaded” when ODR tags are misconfigured or delivery fails.
        if Bundle.main.path(forResource: "tokenizer", ofType: "model") != nil {
            lastFailureReason = nil
            fallback.exitDegradedMode()
            downloadState = .downloaded
            return
        }

        loadInFlight = true
        defer { loadInFlight = false }

        lastFailureReason = nil
        downloadState = .downloading(0)
        #if DEBUG
        print("[ODR] performLoad() started, userInitiated=\(isUserInitiated)")
        #endif

        let outcome = await primary.loadResources()

        #if DEBUG
        print("[ODR] loadResources outcome: \(outcome)")
        #endif

        switch outcome {
        case .loaded:
            fallback.exitDegradedMode()
            downloadState = .downloaded

        case .failed(let failure):
            lastFailureReason = failure.reason
            let degraded: ODRFallbackDeliveryManager.DegradedReason = {
                switch failure.reason {
                case .likelyNetworkUnavailable:
                    return .networkUnavailable
                case .checksumMismatch:
                    return .verificationFailed
                case .likelyInsufficientStorage, .resourceUnavailable, .userCancelled, .unknown:
                    return .odrUnavailable
                }
            }()
            fallback.enterDegradedMode(reason: degraded)

            switch failure.reason {
            case .likelyNetworkUnavailable:
                downloadState = .failed(String(localized: "odr.failure.offline"))
            case .likelyInsufficientStorage:
                downloadState = .failed(String(localized: "odr.failure.storage"))
            case .resourceUnavailable:
                downloadState = .failed(String(localized: "odr.failure.resource"))
            case .checksumMismatch:
                downloadState = .failed(String(localized: "odr.failure.verify"))
            case .userCancelled:
                fallback.exitDegradedMode()
                downloadState = .notDownloaded
                return
            case .unknown:
                downloadState = .failed(String(localized: "odr.failure.generic"))
            }
        }
    }

    /// Cancel in-flight download; returns to .notDownloaded so button shows again.
    public func cancelDownload() {
        primary.cancelOngoingRequest()
        lastFailureReason = nil
        fallback.exitDegradedMode()
        downloadState = .notDownloaded
    }
}
