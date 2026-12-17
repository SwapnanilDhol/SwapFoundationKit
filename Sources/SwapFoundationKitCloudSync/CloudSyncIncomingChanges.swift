/*****************************************************************************
 * CloudSyncIncomingChanges.swift
 * SwapFoundationKit
 *****************************************************************************
 * Copyright (c) 2026 Swapnanil Dhol. All rights reserved.
 *
 * Authors: Swapnanil Dhol <swapnanildhol # gmail.com>
 *
 * Refer to the COPYING file of the official project for license.
 *****************************************************************************/

import Foundation

/// A batch of changes fetched from iCloud for the store to apply.
public struct CloudSyncIncomingChanges: Sendable {
    /// Records created or changed on another device.
    public var modifications: [CloudSyncRecord]
    /// Records deleted on another device.
    public var deletions: [CloudSyncRecordIdentifier]

    public init(modifications: [CloudSyncRecord] = [], deletions: [CloudSyncRecordIdentifier] = []) {
        self.modifications = modifications
        self.deletions = deletions
    }

    public var isEmpty: Bool { modifications.isEmpty && deletions.isEmpty }
}
