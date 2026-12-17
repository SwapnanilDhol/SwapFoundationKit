/*****************************************************************************
 * CloudSyncRecordCoder.swift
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

/// Converts between `CloudSyncRecord` and `CKRecord`. Every app value goes in
/// CloudKit *encrypted* fields, which are encrypted on the device with keys
/// from the user's iCloud Keychain; the server sees only the record name, type
/// and CloudKit's own bookkeeping.
enum CloudSyncRecordCoder {
    private static let payloadKey = "payload"
    private static let versionKey = "version"
    private static let modifiedKey = "modified"

    /// Builds the record to save. `systemFields` are the archived system fields
    /// from the last time this record was seen on the server; with them the
    /// save carries the right change tag, without them it is treated as new.
    static func ckRecord(for record: CloudSyncRecord, zoneID: CKRecordZone.ID, systemFields: Data?) -> CKRecord {
        let ckRecord = systemFields.flatMap(Self.record(fromSystemFields:))
            ?? CKRecord(recordType: record.identifier.collection, recordID: record.identifier.recordID(in: zoneID))
        ckRecord.encryptedValues[payloadKey] = record.payload
        ckRecord.encryptedValues[versionKey] = record.schemaVersion
        ckRecord.encryptedValues[modifiedKey] = record.modifiedAt
        return ckRecord
    }

    /// Reads a fetched record, or nil if it is not one this engine wrote.
    static func record(from ckRecord: CKRecord) -> CloudSyncRecord? {
        guard let identifier = CloudSyncRecordIdentifier(recordName: ckRecord.recordID.recordName),
              identifier.collection == ckRecord.recordType,
              let payload = ckRecord.encryptedValues[payloadKey] as? Data,
              let version = ckRecord.encryptedValues[versionKey] as? Int,
              let modified = ckRecord.encryptedValues[modifiedKey] as? Date else {
            return nil
        }
        return CloudSyncRecord(identifier: identifier, payload: payload, schemaVersion: version, modifiedAt: modified)
    }

    static func systemFields(of ckRecord: CKRecord) -> Data {
        let archiver = NSKeyedArchiver(requiringSecureCoding: true)
        ckRecord.encodeSystemFields(with: archiver)
        archiver.finishEncoding()
        return archiver.encodedData
    }

    private static func record(fromSystemFields data: Data) -> CKRecord? {
        guard let unarchiver = try? NSKeyedUnarchiver(forReadingFrom: data) else { return nil }
        unarchiver.requiresSecureCoding = true
        defer { unarchiver.finishDecoding() }
        return CKRecord(coder: unarchiver)
    }
}
