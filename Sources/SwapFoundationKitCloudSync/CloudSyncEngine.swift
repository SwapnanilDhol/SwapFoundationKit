/*****************************************************************************
 * CloudSyncEngine.swift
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

/// Syncs an app's records with the user's private iCloud database through
/// `CKSyncEngine`.
///
/// What it guarantees:
/// - Every app value is stored in CloudKit encrypted fields. The server sees
///   record names (the app's opaque identifiers), record types and nothing else.
/// - It never deletes or rewrites local data on its own. The store applies
///   fetched changes and decides every conflict between two edits.
/// - An edit beats a delete. A record deleted on one device and changed on
///   another, before either heard of the other, comes back with the change.
/// - It never uploads to a different iCloud account, or re-uploads data the
///   user deleted from iCloud, without the app confirming first.
/// - If the user's encryption keys are reset, it rebuilds the server copy from
///   this device instead of losing it.
/// - Before anything that changes a lot at once (a device's first sync, resuming after an
///   interruption, a large deletion from another device, rebuilding the server copy) it asks
///   the store for a safety copy. A first sync or a resume does not go on without one.
/// - Local changes go out within `sendDelay`, and changes that stall are reported and pushed
///   again (`checkHealth()`). Every step is reported as a `CloudSyncEvent` and kept in a
///   bounded activity list (`activity()`).
public actor CloudSyncEngine: CKSyncEngineDelegate {
    private let configuration: CloudSyncConfiguration
    private let store: any CloudSyncStore
    private let metadata: CloudSyncMetadataStore
    private let zoneID: CKRecordZone.ID
    /// Encrypted copies of files on their way up, and decrypted copies of files on their way to the store.
    private let outbox: URL
    private let inbox: URL
    private var engine: CKSyncEngine?
    private var hold: CloudSyncInterruption?
    private let activityLog: CloudSyncActivityLog
    /// When the oldest local change that has not reached iCloud was reported.
    private var pendingSince: Date?
    /// The send scheduled `sendDelay` after the latest local change.
    private var sendTask: Task<Void, Never>?
    /// When this device's first sync began, until it finishes. Kept on disk so a first sync
    /// interrupted by a quit still finishes (and tidies up) at the next launch.
    private var firstSyncStartedAt: Date?
    private var hasFetchedThisSession = false
    /// The last time each failure category was reported, so a retry loop reports once.
    private var lastReportedFailure: [CloudSyncFailureCategory: Date] = [:]
    private var lastLargeDeletionBackup: Date?
    private var firstSyncMarker: URL { configuration.stateDirectory.appendingPathComponent("first-sync-started.json") }
    private var statusContinuations: [UUID: AsyncStream<CloudSyncStatus>.Continuation] = [:]

    /// Whether an iCloud account can be used right now. Without one the engine waits; it never reports itself up to date.
    private var isAccountAvailable = true

    public private(set) var status: CloudSyncStatus = .stopped

    /// When this device last exchanged changes with iCloud and knows it succeeded: a fetch
    /// that returned, fetched changes that arrived, or sent changes the server accepted.
    public private(set) var lastSyncedAt: Date?

    /// What the engine has done since `start()`. See `CloudSyncCounters`.
    public private(set) var counters = CloudSyncCounters()

    public init(configuration: CloudSyncConfiguration, store: any CloudSyncStore) {
        self.configuration = configuration
        self.store = store
        metadata = CloudSyncMetadataStore(directory: configuration.stateDirectory)
        zoneID = CKRecordZone.ID(zoneName: configuration.zoneName, ownerName: CKCurrentUserDefaultName)
        outbox = configuration.stateDirectory.appendingPathComponent("Outbox", isDirectory: true)
        inbox = configuration.stateDirectory.appendingPathComponent("Inbox", isDirectory: true)
        activityLog = CloudSyncActivityLog(directory: configuration.stateDirectory)
    }

    // MARK: - Lifecycle

    /// Starts syncing. Safe to call at every launch. The first start on a
    /// device creates the zone and uploads everything the store holds.
    public func start() async {
        guard engine == nil else { return }
        // Nothing is in flight before the engine exists, so anything left in these folders is stale.
        try? FileManager.default.removeItem(at: outbox)
        try? FileManager.default.removeItem(at: inbox)
        hold = await metadata.loadHold()
        if let hold, hold.needsConfirmation {
            setStatus(.awaitingConfirmation(hold))
            return
        }
        let savedState = await metadata.loadState()
        let isFirstSync = savedState == nil
        if isFirstSync {
            // Two copies are about to meet. Keep a way back before either changes.
            let localRecords = await store.allRecordIdentifiers().count
            if localRecords > 0, await safetyBackup(.firstSync(localRecords: localRecords)) == false {
                setStatus(.failed(Self.safetyBackupFailureMessage))
                await report(.safetyBackup)
                return
            }
            startFirstSync()
        } else if let started = loadFirstSyncMarker() {
            firstSyncStartedAt = started
        }
        hasFetchedThisSession = false
        lastSyncedAt = await metadata.loadLastSynced()
        let container = CKContainer(identifier: configuration.containerIdentifier)
        // The engine only reports account *changes*. A device that never had an account gets
        // no event, so ask once: without an account nothing is syncing, whatever the engine does.
        isAccountAvailable = ((try? await container.accountStatus()) ?? .couldNotDetermine) == .available
        let engine = CKSyncEngine(
            CKSyncEngine.Configuration(database: container.privateCloudDatabase, stateSerialization: savedState, delegate: self)
        )
        self.engine = engine
        setStatus(hold == .signedOut || isAccountAvailable == false ? .accountUnavailable : .idle)
        await emit(.started(isFirstSync: isFirstSync))
        if savedState == nil {
            await enqueueEverything(on: engine)
        }
    }

    /// Stops syncing. Pending changes stay recorded and go out after the next `start()`.
    public func stop() {
        sendTask?.cancel()
        sendTask = nil
        engine = nil
        setStatus(.stopped)
    }

    /// Continues after an interruption that needed confirmation: the app has
    /// asked the user and it is right to sync this device's data with the
    /// current iCloud account. Syncing restarts from scratch.
    public func confirmAndResume() async {
        if let interruption = hold {
            // Syncing starts over from here; keep a way back first.
            guard await safetyBackup(.beforeResuming(interruption)) else {
                setStatus(.failed(Self.safetyBackupFailureMessage))
                await report(.safetyBackup)
                return
            }
            await emit(.resumed(interruption))
        }
        hold = nil
        await metadata.saveHold(nil)
        await metadata.resetSyncState()
        engine = nil
        await start()
    }

    // MARK: - Local changes

    /// Tells the engine which records changed locally. Call after every local
    /// save and delete, but not for changes the engine itself asked the store to apply.
    ///
    /// Returns false when the engine is not running (stopped, or waiting for
    /// confirmation) and so did not record the changes. The caller should keep
    /// them and offer them again after the next `start()`.
    @discardableResult
    public func recordsDidChange(
        saved: [CloudSyncRecordIdentifier] = [],
        deleted: [CloudSyncRecordIdentifier] = []
    ) -> Bool {
        guard let engine else { return false }
        let changes: [CKSyncEngine.PendingRecordZoneChange] =
            saved.map { .saveRecord($0.recordID(in: zoneID)) } + deleted.map { .deleteRecord($0.recordID(in: zoneID)) }
        guard changes.isEmpty == false else { return true }
        engine.state.add(pendingRecordZoneChanges: changes)
        counters.reportedSaves += saved.count
        counters.reportedDeletes += deleted.count
        if pendingSince == nil { pendingSince = Date() }
        scheduleSend()
        return true
    }

    /// Sends `sendDelay` after the latest local change, so a burst of edits goes out together and quickly.
    private func scheduleSend() {
        sendTask?.cancel()
        let delay = configuration.sendDelay
        // Detached: a change can be reported from inside a CKSyncEngine delegate callback (the
        // duplicate merge after a first sync), and a task started there inherits that callback's
        // context. CKSyncEngine then traps on `sendChanges()` as a re-entrant call.
        sendTask = Task.detached { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(max(0, delay) * 1_000_000_000))
            guard Task.isCancelled == false else { return }
            await self?.sendScheduled()
        }
    }

    private func sendScheduled() async {
        guard hold == nil, let engine, hasPendingChanges else { return }
        do {
            try await engine.sendChanges()
        } catch {
            await report(error)
        }
    }

    /// Fetches now instead of waiting for the engine's own schedule. Throws if the fetch failed.
    public func fetchNow() async throws {
        guard let engine else { return }
        do {
            try await engine.fetchChanges()
        } catch {
            counters.events["fetchNow.error\((error as? CKError)?.code.rawValue ?? -1)", default: 0] += 1
            await report(error)
            throw error
        }
        counters.events["fetchNow.ok", default: 0] += 1
        hasFetchedThisSession = true
        await noteSynced()
        await finishFirstSyncIfDone()
    }

    /// Sends pending changes now instead of waiting for the engine's own schedule.
    public func sendNow() async throws {
        guard let engine else { return }
        do {
            try await engine.sendChanges()
        } catch {
            await report(error)
            throw error
        }
    }

    /// Fetches, then sends anything waiting. For the app to call when it comes to the front,
    /// and on a timer while it is in front, so the screen is current without waiting for a push.
    public func refresh() async {
        guard hold == nil, engine != nil else { return }
        try? await fetchNow()
        if hasPendingChanges { try? await sendNow() }
        await checkHealth()
    }

    /// Reports local changes that have waited longer than `stallThreshold` and pushes them
    /// again. Call it now and then (`refresh()` does).
    public func checkHealth() async {
        guard hold == nil, engine != nil else { return }
        guard hasPendingChanges else {
            pendingSince = nil
            return
        }
        guard let since = pendingSince else {
            pendingSince = Date()
            return
        }
        let waited = Date().timeIntervalSince(since)
        guard waited >= configuration.stallThreshold else { return }
        await emit(.stalled(pendingFor: waited))
        try? await sendNow()
        if hasPendingChanges == false {
            pendingSince = nil
            await emit(.recovered)
        } else {
            // Report the same stall again only after another full threshold.
            pendingSince = Date()
        }
    }

    /// What the engine did recently, newest last. Counts only.
    public func activity() async -> [CloudSyncActivityEntry] {
        await activityLog.load()
    }

    /// Changes from this device that have not reached iCloud yet.
    public var pendingChangeCount: Int {
        engine?.state.pendingRecordZoneChanges.count ?? 0
    }

    // MARK: - Safety and reporting

    static let safetyBackupFailureMessage = "A safety copy of your data could not be made, so syncing did not go on. It will try again."

    private func safetyBackup(_ reason: CloudSyncSafetyReason) async -> Bool {
        let succeeded = await store.makeSafetyBackup(reason: reason)
        await emit(.safetyBackup(reason, succeeded: succeeded))
        return succeeded
    }

    private func emit(_ event: CloudSyncEvent) async {
        configuration.onEvent?(event)
        await activityLog.append(event)
    }

    private func report(_ error: Error) async {
        guard let error = error as? CKError else {
            await report(.other)
            return
        }
        await report(CloudSyncFailureCategory(error))
    }

    /// Reports a failure category at most once every ten minutes: the engine retries in a loop.
    private func report(_ category: CloudSyncFailureCategory) async {
        let now = Date()
        if let last = lastReportedFailure[category], now.timeIntervalSince(last) < 600 { return }
        lastReportedFailure[category] = now
        await emit(.failed(category))
    }

    private func startFirstSync() {
        let now = Date()
        firstSyncStartedAt = now
        if let data = try? JSONEncoder().encode(now) {
            try? FileManager.default.createDirectory(at: configuration.stateDirectory, withIntermediateDirectories: true)
            try? data.write(to: firstSyncMarker, options: .atomic)
        }
    }

    private func loadFirstSyncMarker() -> Date? {
        (try? Data(contentsOf: firstSyncMarker)).flatMap { try? JSONDecoder().decode(Date.self, from: $0) }
    }

    /// A first sync is over once the first fetch came back and nothing is left to send.
    private func finishFirstSyncIfDone() async {
        guard let started = firstSyncStartedAt, hasFetchedThisSession, hasPendingChanges == false, hold == nil else { return }
        firstSyncStartedAt = nil
        try? FileManager.default.removeItem(at: firstSyncMarker)
        let merged = await store.firstSyncDidFinish()
        await emit(.firstSyncFinished(duration: Date().timeIntervalSince(started), sent: counters.sentSaves, fetched: counters.fetchedModifications))
        if merged > 0 { await emit(.duplicatesMerged(count: merged)) }
    }

    private func noteDroppedSave() {
        counters.droppedSaves += 1
    }

    private func noteSynced() async {
        let now = Date()
        lastSyncedAt = now
        await metadata.saveLastSynced(now)
    }

    /// Whether any local change is still waiting to be sent.
    public var hasPendingChanges: Bool {
        guard let engine else { return false }
        return engine.state.pendingRecordZoneChanges.isEmpty == false || engine.state.pendingDatabaseChanges.isEmpty == false
    }

    // MARK: - Status

    /// A stream of status changes, starting with the current status.
    public func statusUpdates() -> AsyncStream<CloudSyncStatus> {
        let id = UUID()
        return AsyncStream { continuation in
            continuation.yield(status)
            statusContinuations[id] = continuation
            continuation.onTermination = { [weak self] _ in
                Task { await self?.removeStatusContinuation(id) }
            }
        }
    }

    private func removeStatusContinuation(_ id: UUID) {
        statusContinuations[id] = nil
    }

    private func setStatus(_ newStatus: CloudSyncStatus) {
        guard newStatus != status else { return }
        status = newStatus
        for continuation in statusContinuations.values { continuation.yield(newStatus) }
    }

    // MARK: - CKSyncEngineDelegate

    public func handleEvent(_ event: CKSyncEngine.Event, syncEngine: CKSyncEngine) async {
        // An engine that was let go (stopped, or interrupted) can still deliver an event or
        // two. They describe a conversation that is over and must not change anything.
        guard syncEngine === engine else {
            counters.events["ignoredFromOldEngine", default: 0] += 1
            return
        }
        switch event {
        case .stateUpdate(let update):
            counters.events["stateUpdate", default: 0] += 1
            await metadata.saveState(update.stateSerialization)
        case .accountChange(let change):
            counters.events["accountChange.\(change.changeType)", default: 0] += 1
            await handleAccountChange(change, syncEngine: syncEngine)
        case .fetchedDatabaseChanges(let changes):
            counters.events["fetchedDatabase.zonesChanged", default: 0] += changes.modifications.count
            counters.events["fetchedDatabase.zonesDeleted", default: 0] += changes.deletions.count
            await handleFetchedDatabaseChanges(changes, syncEngine: syncEngine)
        case .fetchedRecordZoneChanges(let changes):
            counters.events["fetchedZone.records", default: 0] += changes.modifications.count
            counters.events["fetchedZone.recordsInOurZone", default: 0] += changes.modifications.filter { $0.record.recordID.zoneID == zoneID }.count
            counters.events["fetchedZone.deletions", default: 0] += changes.deletions.count
            await handleFetchedRecordZoneChanges(changes, syncEngine: syncEngine)
        case .sentRecordZoneChanges(let changes):
            await handleSentRecordZoneChanges(changes, syncEngine: syncEngine)
        case .sentDatabaseChanges(let changes):
            counters.events["sentDatabase.zonesSaved", default: 0] += changes.savedZones.count
            counters.events["sentDatabase.zoneSaveFailures", default: 0] += changes.failedZoneSaves.count
            for failure in changes.failedZoneSaves {
                Logger.error("Cloud sync could not save its zone: \(failure.error.code.rawValue)", context: "CloudSync")
                setStatus(.failed(failure.error.localizedDescription))
                await report(CloudSyncFailureCategory(failure.error))
            }
        case .willFetchChanges:
            counters.events["willFetchChanges", default: 0] += 1
            setStatus(.fetching)
        case .willSendChanges:
            setStatus(.sending)
        case .didFetchChanges, .didSendChanges:
            if case .didFetchChanges = event { hasFetchedThisSession = true }
            if case .failed = status { break }
            if hold == nil { setStatus(isAccountAvailable ? .idle : .accountUnavailable) }
            // Outside the callback: finishing runs the app's duplicate merge, whose edits must be
            // free to reach the engine again.
            Task.detached { [weak self] in await self?.finishFirstSyncIfDone() }
        case .willFetchRecordZoneChanges:
            counters.events["willFetchZone", default: 0] += 1
        case .didFetchRecordZoneChanges(let result):
            counters.events["didFetchZone", default: 0] += 1
            if let error = result.error {
                counters.events["didFetchZone.error\(error.code.rawValue)", default: 0] += 1
                Logger.error("Cloud sync zone fetch failed: \(error.code.rawValue)", context: "CloudSync")
                await report(CloudSyncFailureCategory(error))
            }
        @unknown default:
            break
        }
    }

    public func nextRecordZoneChangeBatch(
        _ context: CKSyncEngine.SendChangesContext,
        syncEngine: CKSyncEngine
    ) async -> CKSyncEngine.RecordZoneChangeBatch? {
        // Nothing leaves the device while syncing is on hold, or through an engine that was let go.
        guard hold == nil, syncEngine === engine else { return nil }
        let scope = context.options.scope
        let pending = syncEngine.state.pendingRecordZoneChanges.filter { scope.contains($0) }
        guard pending.isEmpty == false else { return nil }

        let store = store
        let metadata = metadata
        let zoneID = zoneID
        let outbox = outbox
        return await CKSyncEngine.RecordZoneChangeBatch(pendingChanges: pending) { [weak self] recordID in
            guard let identifier = CloudSyncRecordIdentifier(recordName: recordID.recordName),
                  let record = await store.record(for: identifier) else {
                // The record is gone locally, so there is nothing to save.
                syncEngine.state.remove(pendingRecordZoneChanges: [.saveRecord(recordID)])
                await self?.noteDroppedSave()
                return nil
            }
            let systemFields = await metadata.systemFields(for: recordID.recordName)
            // Nil means a file could not be read right now (for example the device is locked).
            // The change stays pending and goes out with a later batch, file included.
            return CloudSyncRecordCoder.ckRecord(for: record, zoneID: zoneID, systemFields: systemFields, outbox: outbox)
        }
    }

    // MARK: - Account and zone events

    private func handleAccountChange(_ change: CKSyncEngine.Event.AccountChange, syncEngine: CKSyncEngine) async {
        switch change.changeType {
        case .signIn:
            isAccountAvailable = true
            if hold == .signedOut {
                // Someone signed in after a sign-out. It may be a different person.
                await interrupt(.signedIn)
            } else {
                setStatus(.idle)
                await enqueueEverything(on: syncEngine)
            }
        case .signOut:
            isAccountAvailable = false
            hold = .signedOut
            await metadata.saveHold(.signedOut)
            await metadata.resetSyncState()
            setStatus(.accountUnavailable)
            await store.syncWasInterrupted(.signedOut)
        case .switchAccounts:
            await interrupt(.switchedAccounts)
        @unknown default:
            break
        }
    }

    /// Stops the engine until the app confirms, and forgets per-account sync state.
    private func interrupt(_ interruption: CloudSyncInterruption) async {
        hold = interruption
        await metadata.saveHold(interruption)
        await metadata.resetSyncState()
        sendTask?.cancel()
        engine = nil
        setStatus(.awaitingConfirmation(interruption))
        await emit(.interrupted(interruption))
        await store.syncWasInterrupted(interruption)
    }

    private func handleFetchedDatabaseChanges(
        _ changes: CKSyncEngine.Event.FetchedDatabaseChanges,
        syncEngine: CKSyncEngine
    ) async {
        for deletion in changes.deletions where deletion.zoneID == zoneID {
            // iCloud also reports a past deletion to a device that never had the zone. That
            // device has nothing to confirm: it simply starts the zone again.
            guard await metadata.isZoneKnown() else {
                syncEngine.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: zoneID))])
                continue
            }
            switch deletion.reason {
            case .encryptedDataReset:
                // The user's keys were reset and the server copy is unreadable.
                // This device still has everything, so rebuild the server copy from it.
                Logger.info("Cloud sync is rebuilding the server copy after an encryption key reset", context: "CloudSync")
                _ = await safetyBackup(.rebuildingServerCopy)
                await metadata.resetSyncState()
                await enqueueEverything(on: syncEngine)
            case .deleted, .purged:
                // The data was removed from iCloud on purpose. Putting it back is the user's call.
                await interrupt(.cloudDataDeleted)
            @unknown default:
                await interrupt(.cloudDataDeleted)
            }
        }
    }

    /// Queues the zone and every local record for upload.
    private func enqueueEverything(on engine: CKSyncEngine) async {
        engine.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: zoneID))])
        let identifiers = await store.allRecordIdentifiers()
        guard identifiers.isEmpty == false else { return }
        engine.state.add(pendingRecordZoneChanges: identifiers.map { .saveRecord($0.recordID(in: zoneID)) })
    }

    // MARK: - Fetched records

    private func handleFetchedRecordZoneChanges(
        _ changes: CKSyncEngine.Event.FetchedRecordZoneChanges,
        syncEngine: CKSyncEngine
    ) async {
        guard hold == nil else { return }
        let before = counters
        var pendingSaves = Set<CKRecord.ID>()
        var pendingDeletes = Set<CKRecord.ID>()
        for change in syncEngine.state.pendingRecordZoneChanges {
            switch change {
            case .saveRecord(let id): pendingSaves.insert(id)
            case .deleteRecord(let id): pendingDeletes.insert(id)
            @unknown default: break
            }
        }

        var incoming = CloudSyncIncomingChanges()
        for modification in changes.modifications {
            let ckRecord = modification.record
            guard ckRecord.recordID.zoneID == zoneID else { continue }
            await metadata.setSystemFields(CloudSyncRecordCoder.systemFields(of: ckRecord), for: ckRecord.recordID.recordName)
            guard let server = CloudSyncRecordCoder.record(from: ckRecord, inbox: inbox) else {
                Logger.error("Cloud sync skipped a record it could not read", context: "CloudSync")
                continue
            }
            if pendingDeletes.contains(ckRecord.recordID) {
                // Deleted here, changed on another device. An edit beats a delete: the record comes back.
                syncEngine.state.remove(pendingRecordZoneChanges: [.deleteRecord(ckRecord.recordID)])
                counters.deletesOverruled += 1
            } else if pendingSaves.contains(ckRecord.recordID), let local = await store.record(for: server.identifier) {
                // A record this device also changed and has not sent yet is a conflict.
                switch await store.resolveConflict(local: local, server: server) {
                case .keepLocal:
                    counters.conflictsKeptLocal += 1
                    continue
                case .keepServer:
                    counters.conflictsKeptServer += 1
                    syncEngine.state.remove(pendingRecordZoneChanges: [.saveRecord(ckRecord.recordID)])
                }
            }
            incoming.modifications.append(server)
        }
        for deletion in changes.deletions where deletion.recordID.zoneID == zoneID {
            await metadata.setSystemFields(nil, for: deletion.recordID.recordName)
            guard let identifier = CloudSyncRecordIdentifier(recordName: deletion.recordID.recordName) else { continue }
            if pendingSaves.contains(deletion.recordID), await store.record(for: identifier) != nil {
                // Deleted on another device, changed here and not sent yet. An edit beats a delete:
                // the local record stays and the pending save puts it back on the server.
                counters.deletesOverruled += 1
                continue
            }
            incoming.deletions.append(identifier)
        }
        counters.fetchedModifications += incoming.modifications.count
        counters.fetchedDeletions += incoming.deletions.count
        await metadata.flush()
        await metadata.markZoneKnown()
        if incoming.deletions.count >= configuration.largeDeletionThreshold,
           lastLargeDeletionBackup.map({ Date().timeIntervalSince($0) > 3600 }) ?? true {
            // Another device deleted a lot. The deletions are applied either way (they are the
            // user's), but a copy from just before makes them undoable.
            lastLargeDeletionBackup = Date()
            _ = await safetyBackup(.largeIncomingDeletion(count: incoming.deletions.count))
        }
        if incoming.isEmpty == false {
            await store.apply(incoming)
            await emit(.fetched(modifications: incoming.modifications.count, deletions: incoming.deletions.count))
        }
        await emitConflicts(since: before)
        await noteSynced()
        // The store has copied what it wanted; the decrypted copies do not outlive the batch.
        try? FileManager.default.removeItem(at: inbox)
    }

    // MARK: - Sent records

    private func handleSentRecordZoneChanges(
        _ changes: CKSyncEngine.Event.SentRecordZoneChanges,
        syncEngine: CKSyncEngine
    ) async {
        let before = counters
        for saved in changes.savedRecords {
            await metadata.setSystemFields(CloudSyncRecordCoder.systemFields(of: saved), for: saved.recordID.recordName)
            CloudSyncRecordCoder.removeOutboxFiles(for: saved, outbox: outbox)
        }
        counters.sentSaves += changes.savedRecords.count
        counters.sentDeletes += changes.deletedRecordIDs.count
        if changes.savedRecords.isEmpty == false || changes.deletedRecordIDs.isEmpty == false {
            await metadata.markZoneKnown()
            await noteSynced()
        }
        for deletedID in changes.deletedRecordIDs {
            await metadata.setSystemFields(nil, for: deletedID.recordName)
        }

        var serverWins = CloudSyncIncomingChanges()
        var needsZone = false
        for failure in changes.failedRecordSaves {
            let recordID = failure.record.recordID
            CloudSyncRecordCoder.removeOutboxFiles(for: failure.record, outbox: outbox)
            counters.failedSaves[failure.error.code.rawValue, default: 0] += 1
            switch failure.error.code {
            case .serverRecordChanged:
                // Someone else saved first. Take the server's change tag either way, then let the store decide.
                guard let serverRecord = failure.error.serverRecord else { continue }
                await metadata.setSystemFields(CloudSyncRecordCoder.systemFields(of: serverRecord), for: recordID.recordName)
                guard let server = CloudSyncRecordCoder.record(from: serverRecord, inbox: inbox),
                      let local = await store.record(for: server.identifier) else {
                    syncEngine.state.add(pendingRecordZoneChanges: [.saveRecord(recordID)])
                    continue
                }
                switch await store.resolveConflict(local: local, server: server) {
                case .keepLocal:
                    counters.conflictsKeptLocal += 1
                    syncEngine.state.add(pendingRecordZoneChanges: [.saveRecord(recordID)])
                case .keepServer:
                    counters.conflictsKeptServer += 1
                    serverWins.modifications.append(server)
                }
            case .zoneNotFound, .userDeletedZone:
                needsZone = true
                syncEngine.state.add(pendingRecordZoneChanges: [.saveRecord(recordID)])
            case .unknownItem:
                // The server no longer has the record our change tag refers to. Save it as new.
                await metadata.setSystemFields(nil, for: recordID.recordName)
                syncEngine.state.add(pendingRecordZoneChanges: [.saveRecord(recordID)])
            case .networkFailure, .networkUnavailable, .zoneBusy, .serviceUnavailable, .requestRateLimited,
                 .notAuthenticated, .operationCancelled, .batchRequestFailed:
                // The engine retries these itself.
                break
            case .quotaExceeded:
                setStatus(.failed(failure.error.localizedDescription))
            default:
                Logger.error("Cloud sync could not save a record: \(failure.error.code.rawValue)", context: "CloudSync")
                setStatus(.failed(failure.error.localizedDescription))
            }
        }
        if needsZone {
            syncEngine.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: zoneID))])
        }
        for (_, error) in changes.failedRecordDeletes { counters.failedDeletes[error.code.rawValue, default: 0] += 1 }
        for (recordID, error) in changes.failedRecordDeletes where error.code != .unknownItem {
            Logger.error("Cloud sync could not delete \(recordID.recordName.count)-char record: \(error.code.rawValue)", context: "CloudSync")
        }
        await metadata.flush()
        if serverWins.isEmpty == false {
            await store.apply(serverWins)
        }
        try? FileManager.default.removeItem(at: inbox)

        for failure in changes.failedRecordSaves where failure.error.code != .serverRecordChanged {
            await report(CloudSyncFailureCategory(failure.error))
        }
        let saves = changes.savedRecords.count, deletes = changes.deletedRecordIDs.count
        if saves + deletes > 0 {
            let finished = hasPendingChanges == false
            let latency = finished ? pendingSince.map { Date().timeIntervalSince($0) } : nil
            if finished { pendingSince = nil }
            await emit(.sent(saves: saves, deletes: deletes, latency: latency))
        }
        await emitConflicts(since: before)
        // Outside the callback, as after a fetch: the duplicate merge's edits go back to the engine.
        Task.detached { [weak self] in await self?.finishFirstSyncIfDone() }
    }

    private func emitConflicts(since before: CloudSyncCounters) async {
        let keptLocal = counters.conflictsKeptLocal - before.conflictsKeptLocal
        let keptServer = counters.conflictsKeptServer - before.conflictsKeptServer
        let overruled = counters.deletesOverruled - before.deletesOverruled
        guard keptLocal + keptServer + overruled > 0 else { return }
        await emit(.conflicts(keptLocal: keptLocal, keptServer: keptServer, editsOverDeletes: overruled))
    }
}
