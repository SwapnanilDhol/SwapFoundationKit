/*****************************************************************************
 * CloudSyncResolution.swift
 * SwapFoundationKit
 *****************************************************************************
 * Copyright (c) 2026 Swapnanil Dhol. All rights reserved.
 *
 * Authors: Swapnanil Dhol <swapnanildhol # gmail.com>
 *
 * Refer to the COPYING file of the official project for license.
 *****************************************************************************/

import Foundation

/// How a save conflict ends: the server already holds a different version of
/// a record this device tried to save.
public enum CloudSyncResolution: Sendable {
    /// This device's version wins. The engine saves it again over the server's.
    case keepLocal
    /// The server's version wins. The engine hands it to the store to apply.
    case keepServer
}
