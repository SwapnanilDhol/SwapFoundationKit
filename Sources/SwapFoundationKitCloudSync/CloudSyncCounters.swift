/*****************************************************************************
 * CloudSyncCounters.swift
 * SwapFoundationKit
 *****************************************************************************
 * Copyright (c) 2026 Swapnanil Dhol. All rights reserved.
 *
 * Authors: Swapnanil Dhol <swapnanildhol # gmail.com>
 *
 * Refer to the COPYING file of the official project for license.
 *****************************************************************************/

import Foundation

/// What the engine has done since it started, for diagnostics and tests.
/// Counts only; never record names or content.
public struct CloudSyncCounters: Sendable, Equatable, CustomStringConvertible {
    /// Local changes the app reported with `recordsDidChange`.
    public var reportedSaves = 0
    public var reportedDeletes = 0
    /// Records the server accepted.
    public var sentSaves = 0
    public var sentDeletes = 0
    /// Uploads dropped because the store no longer had the record.
    public var droppedSaves = 0
    /// Failed saves by CloudKit error code.
    public var failedSaves: [Int: Int] = [:]
    public var failedDeletes: [Int: Int] = [:]
    /// Changes fetched from iCloud and handed to the store.
    public var fetchedModifications = 0
    public var fetchedDeletions = 0
    /// Conflicts between two edits, by which side was kept.
    public var conflictsKeptLocal = 0
    public var conflictsKeptServer = 0
    /// Times an edit beat a delete.
    public var deletesOverruled = 0

    /// How often each engine event arrived, and how many items it carried, by name.
    public var events: [String: Int] = [:]

    public init() {}

    public var description: String {
        "reported \(reportedSaves)+\(reportedDeletes)d, sent \(sentSaves)+\(sentDeletes)d, dropped \(droppedSaves), "
            + "failed saves \(failedSaves.sorted { $0.key < $1.key }) deletes \(failedDeletes.sorted { $0.key < $1.key }), "
            + "fetched \(fetchedModifications)+\(fetchedDeletions)d, conflicts local \(conflictsKeptLocal) server \(conflictsKeptServer), "
            + "deletes overruled \(deletesOverruled), events \(events.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: " "))"
    }
}
