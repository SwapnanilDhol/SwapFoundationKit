/*****************************************************************************
 * CloudSyncInterruption.swift
 * SwapFoundationKit
 *****************************************************************************
 * Copyright (c) 2026 Swapnanil Dhol. All rights reserved.
 *
 * Authors: Swapnanil Dhol <swapnanildhol # gmail.com>
 *
 * Refer to the COPYING file of the official project for license.
 *****************************************************************************/

import Foundation

/// Something happened in iCloud that the engine will not act on by itself,
/// because acting could upload one person's data to another person's account
/// or bring back data the user deleted on purpose.
public enum CloudSyncInterruption: String, Sendable, Codable, Equatable {
    /// The iCloud account signed out. Local data stays. Syncing resumes when an
    /// account signs in and the app confirms it.
    case signedOut
    /// An account signed in after a sign-out. It may not be the same person.
    case signedIn
    /// A different account replaced the previous one while the app was not looking.
    case switchedAccounts
    /// The synced data was deleted from iCloud, for example from iCloud storage
    /// settings. Uploading it again must be the user's choice.
    case cloudDataDeleted

    /// Whether the engine stays stopped until `CloudSyncEngine.confirmAndResume()` is called.
    public var needsConfirmation: Bool { self != .signedOut }
}
