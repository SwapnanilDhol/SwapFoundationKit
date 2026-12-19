/*****************************************************************************
 * CloudSyncConfiguration.swift
 * SwapFoundationKit
 *****************************************************************************
 * Copyright (c) 2026 Swapnanil Dhol. All rights reserved.
 *
 * Authors: Swapnanil Dhol <swapnanildhol # gmail.com>
 *
 * Refer to the COPYING file of the official project for license.
 *****************************************************************************/

import Foundation

/// Where and how a `CloudSyncEngine` syncs.
public struct CloudSyncConfiguration: Sendable {
    /// The iCloud container, for example `iCloud.com.example.App`. Always explicit; never the default container.
    public var containerIdentifier: String
    /// The custom zone in the private database that holds every synced record.
    public var zoneName: String
    /// A folder the engine owns, for its sync state and record metadata. It
    /// must be local, unique to this container, and not itself synced or shared.
    public var stateDirectory: URL

    /// How long after a local change the engine sends it, gathering changes made close together.
    /// `CKSyncEngine` on its own can wait much longer.
    public var sendDelay: TimeInterval
    /// Deleting at least this many records in one incoming batch triggers a safety copy first.
    public var largeDeletionThreshold: Int
    /// Local changes waiting longer than this are reported as stalled and pushed again by `checkHealth()`.
    public var stallThreshold: TimeInterval
    /// Receives every `CloudSyncEvent`, for analytics. Called on the engine's actor; keep it quick.
    public var onEvent: (@Sendable (CloudSyncEvent) -> Void)?

    public init(
        containerIdentifier: String,
        zoneName: String,
        stateDirectory: URL,
        sendDelay: TimeInterval = 1.5,
        largeDeletionThreshold: Int = 25,
        stallThreshold: TimeInterval = 120,
        onEvent: (@Sendable (CloudSyncEvent) -> Void)? = nil
    ) {
        self.containerIdentifier = containerIdentifier
        self.zoneName = zoneName
        self.stateDirectory = stateDirectory
        self.sendDelay = sendDelay
        self.largeDeletionThreshold = largeDeletionThreshold
        self.stallThreshold = stallThreshold
        self.onEvent = onEvent
    }
}
