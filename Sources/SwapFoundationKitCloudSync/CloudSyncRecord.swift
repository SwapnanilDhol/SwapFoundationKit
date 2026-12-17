/*****************************************************************************
 * CloudSyncRecord.swift
 * SwapFoundationKit
 *****************************************************************************
 * Copyright (c) 2026 Swapnanil Dhol. All rights reserved.
 *
 * Authors: Swapnanil Dhol <swapnanildhol # gmail.com>
 *
 * Refer to the COPYING file of the official project for license.
 *****************************************************************************/

import Foundation

/// One record as it travels between devices. The engine never looks inside
/// `payload`; it stores the whole value in CloudKit encrypted fields, so
/// nothing the app puts in it is readable on the server.
public struct CloudSyncRecord: Sendable, Equatable {
    public let identifier: CloudSyncRecordIdentifier
    /// The app's encoding of the record. Keep it self-describing (for example JSON) so old builds can skip unknown fields.
    public var payload: Data
    /// The app's schema version for this payload. A build that reads a higher
    /// version than it understands should keep the record but not overwrite it.
    public var schemaVersion: Int
    /// When the user last changed the record, on the device that changed it. Used to settle conflicts.
    public var modifiedAt: Date

    /// Files that belong to the record. See `CloudSyncAsset`. Empty for most records.
    public var assets: [CloudSyncAsset]

    public init(
        identifier: CloudSyncRecordIdentifier,
        payload: Data,
        schemaVersion: Int,
        modifiedAt: Date,
        assets: [CloudSyncAsset] = []
    ) {
        self.identifier = identifier
        self.payload = payload
        self.schemaVersion = schemaVersion
        self.modifiedAt = modifiedAt
        self.assets = assets
    }
}
