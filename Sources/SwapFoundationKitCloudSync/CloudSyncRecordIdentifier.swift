/*****************************************************************************
 * CloudSyncRecordIdentifier.swift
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

/// Names one synced record: a collection (the CloudKit record type) and the
/// app's own stable identifier within it, usually a UUID string.
public struct CloudSyncRecordIdentifier: Hashable, Sendable, Codable {
    public let collection: String
    public let id: String

    public init(collection: String, id: String) {
        self.collection = collection
        self.id = id
    }

    private static let separator: Character = "."

    /// The CloudKit record name. It carries the collection so a bare record ID,
    /// which is all a deletion or a pending change provides, can be mapped back.
    public var recordName: String { "\(collection)\(Self.separator)\(id)" }

    public init?(recordName: String) {
        guard let index = recordName.firstIndex(of: Self.separator) else { return nil }
        let collection = String(recordName[..<index])
        let id = String(recordName[recordName.index(after: index)...])
        guard collection.isEmpty == false, id.isEmpty == false else { return nil }
        self.init(collection: collection, id: id)
    }

    func recordID(in zoneID: CKRecordZone.ID) -> CKRecord.ID {
        CKRecord.ID(recordName: recordName, zoneID: zoneID)
    }
}
