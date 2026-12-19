/*****************************************************************************
 * CloudSyncFailureCategory.swift
 * SwapFoundationKit
 *****************************************************************************
 * Copyright (c) 2026 Swapnanil Dhol. All rights reserved.
 *
 * Authors: Swapnanil Dhol <swapnanildhol # gmail.com>
 *
 * Refer to the COPYING file of the official project for license.
 *****************************************************************************/

import CloudKit
import Foundation

/// A CloudKit failure, reduced to what an app can report and act on.
public enum CloudSyncFailureCategory: String, Sendable, Equatable, CaseIterable {
    /// Offline, or iCloud did not answer. The engine retries by itself.
    case network
    /// iCloud is busy or limiting requests. The engine retries by itself.
    case throttled
    /// The user's iCloud storage is full. Nothing more uploads until they free space.
    case quotaExceeded = "quota_exceeded"
    /// No usable iCloud account, or iCloud is restricted on this device.
    case account
    /// The app's zone was missing or deleted; the engine recreates it.
    case zone
    /// The server and this device disagreed about a record; the store settled it.
    case conflict
    /// A safety copy could not be made, so the engine did not go on.
    case safetyBackup = "safety_backup"
    /// Anything else.
    case other

    public init(_ error: CKError) {
        switch error.code {
        case .networkFailure, .networkUnavailable, .serverResponseLost, .operationCancelled:
            self = .network
        case .zoneBusy, .serviceUnavailable, .requestRateLimited, .limitExceeded, .batchRequestFailed:
            self = .throttled
        case .quotaExceeded:
            self = .quotaExceeded
        case .notAuthenticated, .accountTemporarilyUnavailable, .managedAccountRestricted, .permissionFailure:
            self = .account
        case .zoneNotFound, .userDeletedZone:
            self = .zone
        case .serverRecordChanged:
            self = .conflict
        default:
            self = .other
        }
    }

    /// Whether the engine recovers from this by itself, without the user doing anything.
    public var recoversByItself: Bool {
        switch self {
        case .network, .throttled, .zone, .conflict: return true
        case .quotaExceeded, .account, .safetyBackup, .other: return false
        }
    }
}
