//
// ODRPrimaryDeliveryManager.swift
// ODRManager
//
// Primary on-demand resource delivery — request lifecycle, progress, manifest checksum verify.
//

import Foundation

/// Progress for UI: 0.0...1.0
public typealias ODRProgressHandler = (Double) -> Void

/// Outcome of attempting to access on-demand resources.
public enum ODRResourceAccessResult: Sendable, Equatable {
    case loaded
    case failed(ODRResourceAccessFailure)
}

/// Failure bucket for UI copy and retry policy (no PII).
public struct ODRResourceAccessFailure: Sendable, Equatable {
    public enum Reason: Sendable, Equatable {
        /// Airplane mode, no route, hotspot-only, or URL-style network errors from the stack.
        case likelyNetworkUnavailable
        case likelyInsufficientStorage
        /// Tag not hosted, simulator limitations, or other non-network delivery issues.
        case resourceUnavailable
        case checksumMismatch
        case userCancelled
        case unknown
    }

    public let reason: Reason

    public init(reason: Reason) {
        self.reason = reason
    }
}

/// Primary ODR delivery using `NSBundleResourceRequest`, progress, and manifest SHA-256 checks.
public final class ODRPrimaryDeliveryManager: @unchecked Sendable {

    private let tags: Set<String>
    private let manifest: ODRManifest?
    private var progressHandler: ODRProgressHandler?

    /// Strong reference so the request is not deallocated before the download completes (Bug #8).
    private var resourceRequest: NSBundleResourceRequest?

    public init(tags: Set<String>, manifest: ODRManifest?) {
        self.tags = tags
        self.manifest = manifest
    }

    /// Callback for progress (exposed to UI). Invoke handler on main for UI updates.
    public func setProgressHandler(_ handler: @escaping ODRProgressHandler) {
        progressHandler = handler
    }

    /// Loads resources for the given tags. Verifies checksums against manifest when available.
    /// Tag(s) must match Xcode → Resource Tags; e.g. "tokenizer" or "gemma-tokenizer".
    public func loadResources() async -> ODRResourceAccessResult {
        let request = NSBundleResourceRequest(tags: tags)
        request.loadingPriority = NSBundleResourceRequestLoadingPriorityUrgent
        self.resourceRequest = request

        let observation = request.progress.observe(\.fractionCompleted, options: [.new]) { [weak self] progress, _ in
            self?.progressHandler?(progress.fractionCompleted)
        }
        defer {
            observation.invalidate()
            self.resourceRequest = nil
        }

        do {
            try await request.beginAccessingResources()
            if let manifest = manifest {
                let ok = await verifyAgainstManifest(manifest)
                return ok ? .loaded : .failed(ODRResourceAccessFailure(reason: .checksumMismatch))
            }
            return .loaded
        } catch {
            #if DEBUG
            print("[ODR] beginAccessingResources failed: \(error.localizedDescription)")
            #endif
            return .failed(ODRResourceAccessFailure(reason: Self.classifyAccessFailure(error)))
        }
    }

    private static func classifyAccessFailure(_ error: Error) -> ODRResourceAccessFailure.Reason {
        if error is CancellationError { return .userCancelled }
        let ns = error as NSError

        if ns.domain == NSURLErrorDomain {
            switch ns.code {
            case NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost,
                 NSURLErrorCannotConnectToHost, NSURLErrorTimedOut, NSURLErrorDNSLookupFailed,
                 NSURLErrorInternationalRoamingOff, NSURLErrorCallIsActive, NSURLErrorDataNotAllowed:
                return .likelyNetworkUnavailable
            default:
                break
            }
        }

        if ns.domain == NSCocoaErrorDomain {
            switch ns.code {
            case NSFileWriteOutOfSpaceError:
                return .likelyInsufficientStorage
            default:
                break
            }
        }

        // Heuristic for other NSError domains (BundleKit / ODR vary by OS version).
        let msg = ns.localizedDescription.lowercased()
        if msg.contains("network") || msg.contains("internet") || msg.contains("connection")
            || msg.contains("airplane") {
            return .likelyNetworkUnavailable
        }
        if msg.contains("space") || msg.contains("storage") || msg.contains("disk") {
            return .likelyInsufficientStorage
        }
        if msg.contains("tag") || msg.contains("resource") && msg.contains("not") {
            return .resourceUnavailable
        }

        return .unknown
    }

    /// Cancel in-flight ODR request. Uses Progress.cancel(); caller should reset UI state. (NSBundleResourceRequest has no cancel API; progress.cancel() signals best-effort.)
    public func cancelOngoingRequest() {
        resourceRequest?.progress.cancel()
        resourceRequest = nil
    }

    /// Stops accessing resources when no longer needed.
    public func endAccessingResources() {
        let request = NSBundleResourceRequest(tags: tags)
        request.endAccessingResources()
    }

    private func verifyAgainstManifest(_ manifest: ODRManifest) async -> Bool {
        guard let bundleResourceURL = Bundle.main.resourceURL else { return false }
        for entry in manifest.tags where tags.contains(entry.tag) {
            let url = bundleResourceURL.appendingPathComponent(entry.tag)
            guard let data = try? Data(contentsOf: url) else { continue }
            if ODRManifestVerifier.sha256Hex(data) != entry.sha256 { return false }
        }
        return true
    }
}

/// SHA-256 digest helper for manifest verification.
public enum ODRManifestVerifier {
    public static func sha256Hex(_ data: Data) -> String {
        let digest = SHA256.hash(data: data)
        return Array(digest).map { String(format: "%02x", $0) }.joined()
    }
}

import CryptoKit
