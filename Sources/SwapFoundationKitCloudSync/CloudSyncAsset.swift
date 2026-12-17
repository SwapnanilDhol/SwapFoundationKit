/*****************************************************************************
 * CloudSyncAsset.swift
 * SwapFoundationKit
 *****************************************************************************
 * Copyright (c) 2026 Swapnanil Dhol. All rights reserved.
 *
 * Authors: Swapnanil Dhol <swapnanildhol # gmail.com>
 *
 * Refer to the COPYING file of the official project for license.
 *****************************************************************************/

import Foundation

/// A file that travels with a record, such as a receipt photo.
///
/// The engine encrypts the file on the device with a key made for that file
/// alone, uploads the encrypted copy, and keeps the key in the record's
/// encrypted fields. The server never holds the file in a readable form.
///
/// Files are treated as immutable: one is uploaded when its record is first
/// saved to iCloud and not again. To change a file, save it under a new record.
public struct CloudSyncAsset: Sendable, Equatable {
    /// Names the file within its record. Letters and digits only.
    public let name: String
    /// When sending: the file on this device. Declare it only if the file
    /// exists; if it cannot be read yet, the record waits. When receiving: a temporary,
    /// decrypted copy that exists only until `CloudSyncStore.apply(_:)` returns,
    /// so the store must copy or move it.
    public let fileURL: URL

    public init(name: String, fileURL: URL) {
        self.name = name
        self.fileURL = fileURL
    }
}
