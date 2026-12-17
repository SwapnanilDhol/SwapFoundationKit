/*****************************************************************************
 * CloudSyncMetadataStore.swift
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
import SwapFoundationKit

/// The engine's own files: CloudKit's sync state, the system fields of every
/// record last seen on the server, and whether syncing is on hold. None of it
/// is user data, and all of it can be rebuilt from the server and the store.
actor CloudSyncMetadataStore {
    private let directory: URL
    private let fileManager = FileManager.default
    /// System fields are kept in 256 small files keyed by a hash of the record
    /// name, so saving a batch rewrites a few kilobytes rather than one file
    /// holding every record.
    private var shards: [UInt8: [String: Data]] = [:]
    private var dirtyShards: Set<UInt8> = []

    init(directory: URL) {
        self.directory = directory
    }

    private var stateURL: URL { directory.appendingPathComponent("engine-state.json") }
    private var holdURL: URL { directory.appendingPathComponent("hold.json") }
    private var lastSyncedURL: URL { directory.appendingPathComponent("last-synced.json") }
    private var zoneKnownURL: URL { directory.appendingPathComponent("zone-known") }
    private var systemFieldsDirectory: URL { directory.appendingPathComponent("system-fields", isDirectory: true) }

    // MARK: - Engine state

    func loadState() -> CKSyncEngine.State.Serialization? {
        guard let data = try? Data(contentsOf: stateURL) else { return nil }
        return try? JSONDecoder().decode(CKSyncEngine.State.Serialization.self, from: data)
    }

    func saveState(_ state: CKSyncEngine.State.Serialization) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        write(data, to: stateURL)
    }

    // MARK: - Hold

    func loadHold() -> CloudSyncInterruption? {
        guard let data = try? Data(contentsOf: holdURL) else { return nil }
        return try? JSONDecoder().decode(CloudSyncInterruption.self, from: data)
    }

    func saveHold(_ hold: CloudSyncInterruption?) {
        guard let hold, let data = try? JSONEncoder().encode(hold) else {
            try? fileManager.removeItem(at: holdURL)
            return
        }
        write(data, to: holdURL)
    }

    // MARK: - Last sync

    func loadLastSynced() -> Date? {
        guard let data = try? Data(contentsOf: lastSyncedURL) else { return nil }
        return try? JSONDecoder().decode(Date.self, from: data)
    }

    func saveLastSynced(_ date: Date) {
        guard let data = try? JSONEncoder().encode(date) else { return }
        write(data, to: lastSyncedURL)
    }

    // MARK: - Zone

    /// Whether this device has exchanged anything with the zone since its sync state was last reset.
    func isZoneKnown() -> Bool {
        fileManager.fileExists(atPath: zoneKnownURL.path)
    }

    func markZoneKnown() {
        guard isZoneKnown() == false else { return }
        write(Data(), to: zoneKnownURL)
    }

    // MARK: - System fields

    func systemFields(for recordName: String) -> Data? {
        loadShard(Self.shard(for: recordName))[recordName]
    }

    func setSystemFields(_ data: Data?, for recordName: String) {
        let key = Self.shard(for: recordName)
        var shard = loadShard(key)
        guard shard[recordName] != data else { return }
        shard[recordName] = data
        shards[key] = shard
        dirtyShards.insert(key)
    }

    /// Writes changed shards to disk. Call after handling a batch.
    func flush() {
        for key in dirtyShards {
            let url = shardURL(key)
            guard let shard = shards[key], shard.isEmpty == false,
                  let data = try? PropertyListEncoder().encode(shard) else {
                try? fileManager.removeItem(at: url)
                continue
            }
            write(data, to: url)
        }
        dirtyShards.removeAll()
    }

    /// Forgets everything tied to the current account's server copy. The hold marker is kept.
    func resetSyncState() {
        try? fileManager.removeItem(at: stateURL)
        try? fileManager.removeItem(at: lastSyncedURL)
        try? fileManager.removeItem(at: zoneKnownURL)
        try? fileManager.removeItem(at: systemFieldsDirectory)
        shards.removeAll()
        dirtyShards.removeAll()
    }

    // MARK: - Files

    private func loadShard(_ key: UInt8) -> [String: Data] {
        if let shard = shards[key] { return shard }
        let loaded = (try? Data(contentsOf: shardURL(key)))
            .flatMap { try? PropertyListDecoder().decode([String: Data].self, from: $0) } ?? [:]
        shards[key] = loaded
        return loaded
    }

    private func shardURL(_ key: UInt8) -> URL {
        systemFieldsDirectory.appendingPathComponent(String(format: "%02x.plist", key))
    }

    /// FNV-1a, so a record always lands in the same shard across launches (`hashValue` is seeded per process).
    private static func shard(for recordName: String) -> UInt8 {
        var hash: UInt32 = 2_166_136_261
        for byte in recordName.utf8 {
            hash ^= UInt32(byte)
            hash = hash &* 16_777_619
        }
        return UInt8(truncatingIfNeeded: hash)
    }

    private func write(_ data: Data, to url: URL) {
        do {
            try fileManager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            #if os(iOS)
            try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            #else
            try data.write(to: url, options: .atomic)
            #endif
            // Sync state is tied to this device's conversation with the server; restoring it elsewhere would be wrong.
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            var mutableURL = directory
            try? mutableURL.setResourceValues(values)
        } catch {
            Logger.error("Cloud sync metadata write failed: \(error.localizedDescription)", context: "CloudSync")
        }
    }
}
