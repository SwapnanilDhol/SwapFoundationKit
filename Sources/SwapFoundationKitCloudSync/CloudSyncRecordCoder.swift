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
import CryptoKit
import Foundation
import SwapFoundationKit

/// Converts between `CloudSyncRecord` and `CKRecord`. Every app value goes in
/// CloudKit *encrypted* fields, which are encrypted on the device with keys
/// from the user's iCloud Keychain; the server sees only the record name, type
/// and CloudKit's own bookkeeping.
enum CloudSyncRecordCoder {
    private static let payloadKey = "payload"
    private static let versionKey = "version"
    private static let modifiedKey = "modified"

    private static let assetPrefix = "asset_"
    private static let assetKeyPrefix = "assetKey_"

    /// Builds the record to save. `systemFields` are the archived system fields
    /// from the last time this record was seen on the server; with them the
    /// save carries the right change tag, without them it is treated as new.
    ///
    /// Files are attached only to a record that is new to the server. Each is
    /// encrypted into `outbox` with its own key; the key travels in an encrypted field.
    ///
    /// Returns nil if a file cannot be read right now. A record never goes up
    /// without a file it declares, because the file would not be sent later.
    static func ckRecord(for record: CloudSyncRecord, zoneID: CKRecordZone.ID, systemFields: Data?, outbox: URL) -> CKRecord? {
        let existing = systemFields.flatMap(Self.record(fromSystemFields:))
        let ckRecord = existing
            ?? CKRecord(recordType: record.identifier.collection, recordID: record.identifier.recordID(in: zoneID))
        ckRecord.encryptedValues[payloadKey] = record.payload
        ckRecord.encryptedValues[versionKey] = record.schemaVersion
        ckRecord.encryptedValues[modifiedKey] = record.modifiedAt
        if existing == nil {
            for asset in record.assets where isValidAssetName(asset.name) {
                guard attach(asset, to: ckRecord, outbox: outbox) else { return nil }
            }
        }
        return ckRecord
    }

    /// Reads a fetched record, or nil if it is not one this engine wrote.
    /// Files that came with it are decrypted into `inbox`.
    static func record(from ckRecord: CKRecord, inbox: URL) -> CloudSyncRecord? {
        guard let identifier = CloudSyncRecordIdentifier(recordName: ckRecord.recordID.recordName),
              identifier.collection == ckRecord.recordType,
              let payload = ckRecord.encryptedValues[payloadKey] as? Data,
              let version = ckRecord.encryptedValues[versionKey] as? Int,
              let modified = ckRecord.encryptedValues[modifiedKey] as? Date else {
            return nil
        }
        var assets: [CloudSyncAsset] = []
        for key in ckRecord.allKeys() where key.hasPrefix(assetPrefix) {
            let name = String(key.dropFirst(assetPrefix.count))
            if let asset = detach(name: name, from: ckRecord, inbox: inbox) { assets.append(asset) }
        }
        return CloudSyncRecord(
            identifier: identifier, payload: payload, schemaVersion: version, modifiedAt: modified,
            assets: assets.sorted { $0.name < $1.name }
        )
    }

    /// The encrypted copy of a record's file, waiting in `outbox` to be uploaded.
    static func outboxURL(recordName: String, assetName: String, outbox: URL) -> URL {
        let digest = SHA256.hash(data: Data("\(recordName)/\(assetName)".utf8))
        return outbox.appendingPathComponent(digest.map { String(format: "%02x", $0) }.joined())
    }

    /// Removes the encrypted copies made for a record once its save has been answered.
    static func removeOutboxFiles(for record: CKRecord, outbox: URL) {
        for key in record.allKeys() where key.hasPrefix(assetPrefix) {
            let name = String(key.dropFirst(assetPrefix.count))
            try? FileManager.default.removeItem(
                at: outboxURL(recordName: record.recordID.recordName, assetName: name, outbox: outbox)
            )
        }
    }

    private static func isValidAssetName(_ name: String) -> Bool {
        name.isEmpty == false && name.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) }
    }

    private static func attach(_ asset: CloudSyncAsset, to ckRecord: CKRecord, outbox: URL) -> Bool {
        do {
            let plain = try Data(contentsOf: asset.fileURL, options: .mappedIfSafe)
            let key = SymmetricKey(size: .bits256)
            guard let sealed = try AES.GCM.seal(plain, using: key).combined else { return false }
            try FileManager.default.createDirectory(at: outbox, withIntermediateDirectories: true)
            let url = outboxURL(recordName: ckRecord.recordID.recordName, assetName: asset.name, outbox: outbox)
            try sealed.write(to: url, options: .atomic)
            ckRecord[assetPrefix + asset.name] = CKAsset(fileURL: url)
            ckRecord.encryptedValues[assetKeyPrefix + asset.name] = key.withUnsafeBytes { Data($0) }
            return true
        } catch {
            Logger.error("Cloud sync could not prepare a file for upload: \(error.localizedDescription)", context: "CloudSync")
            return false
        }
    }

    private static func detach(name: String, from ckRecord: CKRecord, inbox: URL) -> CloudSyncAsset? {
        guard let ckAsset = ckRecord[assetPrefix + name] as? CKAsset,
              let downloaded = ckAsset.fileURL,
              let keyData = ckRecord.encryptedValues[assetKeyPrefix + name] as? Data else {
            return nil
        }
        do {
            let sealed = try AES.GCM.SealedBox(combined: Data(contentsOf: downloaded, options: .mappedIfSafe))
            let plain = try AES.GCM.open(sealed, using: SymmetricKey(data: keyData))
            try FileManager.default.createDirectory(at: inbox, withIntermediateDirectories: true)
            let url = inbox.appendingPathComponent(UUID().uuidString)
            try plain.write(to: url, options: .atomic)
            return CloudSyncAsset(name: name, fileURL: url)
        } catch {
            Logger.error("Cloud sync could not read a downloaded file: \(error.localizedDescription)", context: "CloudSync")
            return nil
        }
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
