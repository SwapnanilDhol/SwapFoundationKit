/*****************************************************************************
 * CloudSyncSafetyReason.swift
 * SwapFoundationKit
 *****************************************************************************
 * Copyright (c) 2026 Swapnanil Dhol. All rights reserved.
 *
 * Authors: Swapnanil Dhol <swapnanildhol # gmail.com>
 *
 * Refer to the COPYING file of the official project for license.
 *****************************************************************************/

import Foundation

/// Why the engine asks the app for a safety copy of its data before going on.
///
/// The engine never deletes local data on its own, but syncing can still change a lot at once:
/// a device's first sync merges two copies, confirming an interruption starts over with a new
/// server copy, and another device can delete many records in one go. Before each of these the
/// engine calls `CloudSyncStore.makeSafetyBackup(reason:)`, so whatever happens next can be undone
/// by restoring that copy.
public enum CloudSyncSafetyReason: Sendable, Equatable {
    /// This device is about to sync for the first time and already holds records.
    case firstSync(localRecords: Int)
    /// The app confirmed an interruption; syncing starts over.
    case beforeResuming(CloudSyncInterruption)
    /// Another device deleted at least `CloudSyncConfiguration.largeDeletionThreshold` records in one batch.
    case largeIncomingDeletion(count: Int)
    /// The server copy is about to be rebuilt from this device after an encryption key reset.
    case rebuildingServerCopy

    /// A short, stable name for logs and analytics.
    public var name: String {
        switch self {
        case .firstSync: return "first_sync"
        case .beforeResuming: return "before_resuming"
        case .largeIncomingDeletion: return "large_incoming_deletion"
        case .rebuildingServerCopy: return "rebuilding_server_copy"
        }
    }
}
