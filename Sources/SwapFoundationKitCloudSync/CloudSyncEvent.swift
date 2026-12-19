/*****************************************************************************
 * CloudSyncEvent.swift
 * SwapFoundationKit
 *****************************************************************************
 * Copyright (c) 2026 Swapnanil Dhol. All rights reserved.
 *
 * Authors: Swapnanil Dhol <swapnanildhol # gmail.com>
 *
 * Refer to the COPYING file of the official project for license.
 *****************************************************************************/

import Foundation

/// Something the engine did, for the app's analytics and for `CloudSyncEngine.activity()`.
/// Counts and categories only: never record names or content.
public enum CloudSyncEvent: Sendable, Equatable {
    /// The engine started. `isFirstSync` is true when this device has never synced with this account.
    case started(isFirstSync: Bool)
    /// A device's first sync finished: everything was sent and the first fetch came back.
    case firstSyncFinished(duration: TimeInterval, sent: Int, fetched: Int)
    /// Local changes reached iCloud. `latency` is how long the oldest of them waited, when known.
    case sent(saves: Int, deletes: Int, latency: TimeInterval?)
    /// Changes from other devices were applied here.
    case fetched(modifications: Int, deletions: Int)
    /// Two devices changed the same records before hearing of each other, and the store settled it.
    case conflicts(keptLocal: Int, keptServer: Int, editsOverDeletes: Int)
    /// Something failed. The engine retries `recoversByItself` failures on its own.
    case failed(CloudSyncFailureCategory)
    /// The engine stopped for the app to confirm (see `CloudSyncInterruption`).
    case interrupted(CloudSyncInterruption)
    /// The app confirmed and syncing started over.
    case resumed(CloudSyncInterruption)
    /// A safety copy was asked for. When it failed the engine did not go on (first sync, resuming).
    case safetyBackup(CloudSyncSafetyReason, succeeded: Bool)
    /// Local changes waited longer than `CloudSyncConfiguration.stallThreshold` to reach iCloud.
    case stalled(pendingFor: TimeInterval)
    /// Changes that had stalled went out after the engine pushed them.
    case recovered
    /// The app asked the store to tidy up after a first sync (see `CloudSyncStore.firstSyncDidFinish`), and it merged this many duplicates.
    case duplicatesMerged(count: Int)

    /// A stable event name for analytics, `cloud_sync_<kind>`.
    public var analyticsName: String {
        switch self {
        case .started: return "cloud_sync_started"
        case .firstSyncFinished: return "cloud_sync_first_sync_finished"
        case .sent: return "cloud_sync_sent"
        case .fetched: return "cloud_sync_fetched"
        case .conflicts: return "cloud_sync_conflicts"
        case .failed: return "cloud_sync_failed"
        case .interrupted: return "cloud_sync_interrupted"
        case .resumed: return "cloud_sync_resumed"
        case .safetyBackup: return "cloud_sync_safety_backup"
        case .stalled: return "cloud_sync_stalled"
        case .recovered: return "cloud_sync_recovered"
        case .duplicatesMerged: return "cloud_sync_duplicates_merged"
        }
    }

    /// Bounded parameters for analytics: counts are bucketed, durations rounded to seconds.
    public var analyticsParameters: [String: String] {
        switch self {
        case .started(let isFirstSync):
            return ["first_sync": isFirstSync ? "true" : "false"]
        case .firstSyncFinished(let duration, let sent, let fetched):
            return ["duration_seconds": Self.seconds(duration), "sent": Self.bucket(sent), "fetched": Self.bucket(fetched)]
        case .sent(let saves, let deletes, let latency):
            var parameters = ["saves": Self.bucket(saves), "deletes": Self.bucket(deletes)]
            if let latency { parameters["latency_seconds"] = Self.seconds(latency) }
            return parameters
        case .fetched(let modifications, let deletions):
            return ["modifications": Self.bucket(modifications), "deletions": Self.bucket(deletions)]
        case .conflicts(let keptLocal, let keptServer, let editsOverDeletes):
            return ["kept_local": Self.bucket(keptLocal), "kept_server": Self.bucket(keptServer), "edits_over_deletes": Self.bucket(editsOverDeletes)]
        case .failed(let category):
            return ["category": category.rawValue, "recovers_by_itself": category.recoversByItself ? "true" : "false"]
        case .interrupted(let interruption), .resumed(let interruption):
            return ["interruption": interruption.rawValue]
        case .safetyBackup(let reason, let succeeded):
            return ["reason": reason.name, "succeeded": succeeded ? "true" : "false"]
        case .stalled(let pendingFor):
            return ["pending_seconds": Self.seconds(pendingFor)]
        case .recovered:
            return [:]
        case .duplicatesMerged(let count):
            return ["count": Self.bucket(count)]
        }
    }

    /// Exact counts for the activity list on this device (`CloudSyncActivityEntry.details`).
    /// Still never record names or content; analytics get the bucketed `analyticsParameters`.
    public var activityDetails: [String: String] {
        switch self {
        case .firstSyncFinished(let duration, let sent, let fetched):
            return ["duration_seconds": Self.seconds(duration), "sent": String(sent), "fetched": String(fetched)]
        case .sent(let saves, let deletes, let latency):
            var details = ["saves": String(saves), "deletes": String(deletes)]
            if let latency { details["latency_seconds"] = Self.seconds(latency) }
            return details
        case .fetched(let modifications, let deletions):
            return ["modifications": String(modifications), "deletions": String(deletions)]
        case .conflicts(let keptLocal, let keptServer, let editsOverDeletes):
            return ["kept_local": String(keptLocal), "kept_server": String(keptServer), "edits_over_deletes": String(editsOverDeletes)]
        case .safetyBackup(let reason, let succeeded):
            var details = ["reason": reason.name, "succeeded": succeeded ? "true" : "false"]
            if case .largeIncomingDeletion(let count) = reason { details["count"] = String(count) }
            if case .firstSync(let localRecords) = reason { details["count"] = String(localRecords) }
            return details
        case .duplicatesMerged(let count):
            return ["count": String(count)]
        default:
            return analyticsParameters
        }
    }

    /// Whether this is worth a line in the activity list a person reads.
    public var isNotable: Bool {
        switch self {
        case .sent(let saves, let deletes, _): return saves + deletes > 0
        case .fetched(let modifications, let deletions): return modifications + deletions > 0
        default: return true
        }
    }

    /// 0, 1, 2-5, 6-20, 21-100, 101-1000, 1000+: enough to see scale without fingerprinting a ledger.
    static func bucket(_ count: Int) -> String {
        switch count {
        case ..<1: return "0"
        case 1: return "1"
        case 2...5: return "2-5"
        case 6...20: return "6-20"
        case 21...100: return "21-100"
        case 101...1000: return "101-1000"
        default: return "1000+"
        }
    }

    static func seconds(_ interval: TimeInterval) -> String {
        String(Int(interval.rounded()))
    }
}
