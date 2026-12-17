/*****************************************************************************
 * CloudSyncStatus.swift
 * SwapFoundationKit
 *****************************************************************************
 * Copyright (c) 2026 Swapnanil Dhol. All rights reserved.
 *
 * Authors: Swapnanil Dhol <swapnanildhol # gmail.com>
 *
 * Refer to the COPYING file of the official project for license.
 *****************************************************************************/

import Foundation

/// What the engine is doing, for the app to show.
public enum CloudSyncStatus: Sendable, Equatable {
    /// Not started, or stopped.
    case stopped
    /// Up to date as far as the engine knows.
    case idle
    case fetching
    case sending
    /// No usable iCloud account.
    case accountUnavailable
    /// Stopped until the app confirms it is right to continue. See `CloudSyncInterruption`.
    case awaitingConfirmation(CloudSyncInterruption)
    /// The last operation failed. The engine keeps retrying on its own schedule.
    case failed(String)
}
