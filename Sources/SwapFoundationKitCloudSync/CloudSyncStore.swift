/*****************************************************************************
 * CloudSyncStore.swift
 * SwapFoundationKit
 *****************************************************************************
 * Copyright (c) 2026 Swapnanil Dhol. All rights reserved.
 *
 * Authors: Swapnanil Dhol <swapnanildhol # gmail.com>
 *
 * Refer to the COPYING file of the official project for license.
 *****************************************************************************/

import Foundation

/// The app's local database, as the sync engine sees it. The engine owns the
/// CloudKit conversation; the store owns the data and every decision about it.
///
/// All methods may be called off the main thread, in any order, and more than
/// once for the same record. Implementations must be idempotent.
public protocol CloudSyncStore: AnyObject, Sendable {
    /// The current local value of a record the engine is about to upload, or
    /// nil if it no longer exists locally (the engine then drops the upload).
    func record(for identifier: CloudSyncRecordIdentifier) async -> CloudSyncRecord?

    /// Applies changes fetched from iCloud. The store must not report these
    /// back to the engine as local changes, or they would be uploaded again.
    func apply(_ changes: CloudSyncIncomingChanges) async

    /// Settles a conflict between this device's version and the server's.
    func resolveConflict(local: CloudSyncRecord, server: CloudSyncRecord) async -> CloudSyncResolution

    /// Every record the store holds. The engine asks when the server copy has
    /// to be rebuilt from this device: first sync, a deleted zone, or an
    /// encryption key reset.
    func allRecordIdentifiers() async -> [CloudSyncRecordIdentifier]

    /// Syncing was interrupted. The engine has discarded its own per-account
    /// sync state and never touches the store's data. For interruptions that
    /// need confirmation the app should ask the user, then call
    /// `CloudSyncEngine.confirmAndResume()`.
    func syncWasInterrupted(_ interruption: CloudSyncInterruption) async

    /// Makes a copy of the app's data that the user can restore, before the engine does
    /// something that changes a lot at once (see `CloudSyncSafetyReason`). Return false if no
    /// copy could be made: for a first sync or a resume the engine then stops and tries again
    /// at the next `start()`, rather than going on without a way back.
    ///
    /// The default makes no copy and returns true. Apps that hold user data should implement it.
    func makeSafetyBackup(reason: CloudSyncSafetyReason) async -> Bool

    /// Called once when this device's first sync has finished (everything sent, the first
    /// fetch applied). The place to merge things two devices made independently before they
    /// synced, such as two tags with the same name. Return how many duplicates were merged.
    /// Any merge must be an ordinary local change, so it syncs to the other devices.
    ///
    /// The default merges nothing.
    func firstSyncDidFinish() async -> Int
}

public extension CloudSyncStore {
    func makeSafetyBackup(reason: CloudSyncSafetyReason) async -> Bool { true }
    func firstSyncDidFinish() async -> Int { 0 }
}
