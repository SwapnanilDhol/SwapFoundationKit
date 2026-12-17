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

    public init(containerIdentifier: String, zoneName: String, stateDirectory: URL) {
        self.containerIdentifier = containerIdentifier
        self.zoneName = zoneName
        self.stateDirectory = stateDirectory
    }
}
