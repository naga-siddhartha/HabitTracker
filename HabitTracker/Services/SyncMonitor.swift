import CloudKit
import CoreData
import Foundation
import OSLog
import Observation

/// Reports real CloudKit sync activity. SwiftData mirrors through NSPersistentCloudKitContainer,
/// which posts an event for every setup, import and export, so the UI can show what is actually
/// happening instead of a fake "Sync now" spinner.
@available(iOS 17.0, macOS 14.0, *)
@MainActor
@Observable
final class SyncMonitor {
    static let shared = SyncMonitor()

    private(set) var isSyncing = false
    private(set) var lastSuccessfulSync: Date?
    private(set) var lastError: String?

    @ObservationIgnored private var inFlight = Set<UUID>()
    @ObservationIgnored private var reportedErrorThisLaunch = false
    @ObservationIgnored private var observer: NSObjectProtocol?
    @ObservationIgnored private var pendingRemoteRefresh: Task<Void, Never>?
    private let logger = Logger(subsystem: "com.nagasiddharthadonepudi.HabitTracker", category: "Sync")

    private init() {
        observer = NotificationCenter.default.addObserver(
            forName: NSPersistentCloudKitContainer.eventChangedNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let event = note.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
                    as? NSPersistentCloudKitContainer.Event else { return }
            let id = event.identifier
            let type = event.type
            let ended = event.endDate
            let succeeded = event.succeeded
            let error = event.error
            MainActor.assumeIsolated {
                self?.handle(id: id, type: type, endDate: ended, succeeded: succeeded, error: error)
            }
        }
    }

    /// Call once at launch so events are captured from the start.
    func start() {}

    private func handle(id: UUID, type: NSPersistentCloudKitContainer.EventType, endDate: Date?, succeeded: Bool, error: Error?) {
        guard let endDate else {
            inFlight.insert(id)
            isSyncing = true
            return
        }
        inFlight.remove(id)
        isSyncing = !inFlight.isEmpty
        if succeeded {
            lastSuccessfulSync = endDate
            lastError = nil
            if type == .import { scheduleRemoteRefresh() }
        } else if let error {
            let nsError = error as NSError
            logger.error("sync \(type.rawValue, privacy: .public) failed — domain: \(nsError.domain, privacy: .public) code: \(nsError.code) desc: \(error.localizedDescription, privacy: .public)")
            if let underlying = nsError.userInfo[NSUnderlyingErrorKey] as? NSError {
                logger.error("underlying: domain=\(underlying.domain, privacy: .public) code=\(underlying.code) desc=\(underlying.localizedDescription, privacy: .public)")
            }
            lastError = friendlyMessage(for: nsError)
            if !reportedErrorThisLaunch {
                reportedErrorThisLaunch = true
                Analytics.track(.syncError)
            }
        }
    }

    private func friendlyMessage(for error: NSError) -> String {
        if error.domain == CKErrorDomain {
            switch CKError.Code(rawValue: error.code) {
            case .notAuthenticated:
                return "Not signed in to iCloud. Go to Settings to sign in."
            case .networkUnavailable, .networkFailure:
                return "No internet connection. Will retry when back online."
            case .quotaExceeded:
                return "iCloud storage is full. Free up space to continue syncing."
            case .accountTemporarilyUnavailable:
                return "iCloud is temporarily unavailable. Will retry shortly."
            case .zoneNotFound, .userDeletedZone:
                return "Sync zone was reset. Reconnecting to iCloud."
            default:
                break
            }
        }
        // Check nested CKError inside a compound error
        if let wrapped = error.userInfo[NSUnderlyingErrorKey] as? NSError,
           wrapped.domain == CKErrorDomain {
            return friendlyMessage(for: wrapped)
        }
        return "Sync error. Will retry shortly."
    }

    /// Imports arrive in bursts; refresh derived state once things settle.
    private func scheduleRemoteRefresh() {
        pendingRemoteRefresh?.cancel()
        pendingRemoteRefresh = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            HabitStore.shared.handleRemoteChanges()
        }
    }
}

// MARK: - Status text

/// Short user-facing sync status.
@available(iOS 17.0, macOS 14.0, *)
@MainActor
enum SyncStatus {
    /// One short line for Settings and the account menu.
    static func summary(monitor: SyncMonitor, provider: ModelContainerProvider) -> String {
        if provider.cloudSetupError != nil { return "Sync unavailable" }
        if !provider.isCloudSyncEnabled { return "Sync off" }
        if monitor.isSyncing { return "Syncing…" }
        if let err = monitor.lastError { return err }
        if let last = monitor.lastSuccessfulSync {
            return "Up to date · " + last.formatted(.relative(presentation: .named))
        }
        return "Waiting for iCloud"
    }
}
