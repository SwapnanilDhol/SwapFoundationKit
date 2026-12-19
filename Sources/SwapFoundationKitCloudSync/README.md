# SwapFoundationKitCloudSync

Syncs an app's records with the user's private iCloud database using `CKSyncEngine` (iOS 17, macOS 14).

The engine owns the CloudKit conversation. The app owns its data: it implements `CloudSyncStore` over its own database, tells the engine which records changed, and applies what the engine fetches.

```swift
let engine = CloudSyncEngine(
    configuration: CloudSyncConfiguration(
        containerIdentifier: "iCloud.com.example.App",
        zoneName: "Ledger",
        stateDirectory: applicationSupport.appendingPathComponent("CloudSync")
    ),
    store: myStore
)
await engine.start()
await engine.recordsDidChange(saved: [CloudSyncRecordIdentifier(collection: "Transaction", id: id.uuidString)])
```

## What it guarantees

- **Encrypted fields only.** A record's payload, schema version and modified date go in CloudKit encrypted fields, encrypted on the device with keys from the user's iCloud Keychain. The server sees the record name (your opaque identifier), the record type and CloudKit's own bookkeeping.
- **Local data is never deleted or rewritten by the engine.** The store applies fetched changes and settles every conflict between two edits (`resolveConflict`).
- **An edit beats a delete.** A record deleted on one device and changed on another, before either heard of the other, comes back with the change.
- **Files are encrypted before upload.** Each `CloudSyncAsset` is encrypted on the device with its own AES-256-GCM key. The key travels in the record's encrypted fields, so the stored file is unreadable without the user's iCloud Keychain.
- **No silent uploads to another account.** After a sign-out and sign-in, an account switch, or the synced data being deleted from iCloud, the engine stops and reports a `CloudSyncInterruption`. It resumes only after `confirmAndResume()`.
- **Key reset recovery.** If the user's encryption keys are reset, the engine rebuilds the server copy from the device.

## What the app must do

- Add the iCloud (CloudKit) capability with the container, and the remote notifications capability, to each target that syncs.
- Deploy the CloudKit schema: one record type per collection, each with encrypted fields `payload` (Bytes), `version` (Int64) and `modified` (Date/Time).
- Call `recordsDidChange` for local saves and deletes only, never for changes it applied in `apply(_:)`.
- Keep payloads under CloudKit's 1 MB record limit. Send large files (receipts, photos) as `CloudSyncAsset`s on the record, and add an Asset field `asset_<name>` and an encrypted Bytes field `assetKey_<name>` to that record type.
- Keep `stateDirectory` local and unique per container.

## Safety, speed and reporting

What an app gets without writing more code, and what it can add:

- **Safety copies.** Before a device's first sync (when it already holds records), before `confirmAndResume()`, before applying a batch from another device that deletes at least `largeDeletionThreshold` records (at most once an hour), and before rebuilding the server copy, the engine calls `CloudSyncStore.makeSafetyBackup(reason:)`. Implement it with the app's own backup. A first sync or a resume does not go on if it returns false: the engine reports `failed(.safetyBackup)` and tries again at the next `start()`.
- **Tidying after a first sync.** `CloudSyncStore.firstSyncDidFinish()` runs once when a device's first sync is over (survives a quit mid-sync). Merge things two devices made independently there, as ordinary local changes, and return how many.
- **Quick delivery.** A local change is sent `sendDelay` (1.5 s) after the last one in a burst, instead of whenever `CKSyncEngine` gets to it. Call `refresh()` when the app comes to the front, and every 30 s or so while it is in front, so another device's change shows without waiting for a push.
- **Stalls.** `checkHealth()` (called by `refresh()`) reports changes that waited longer than `stallThreshold` and sends them again.
- **Events.** `CloudSyncConfiguration.onEvent` receives every `CloudSyncEvent`: started, first sync finished, sent (with how long the oldest change waited), fetched, conflicts settled, failures by `CloudSyncFailureCategory`, interruptions, resumes, safety copies, stalls, recoveries, duplicates merged. `analyticsName` and `analyticsParameters` (counts in buckets) forward straight to an analytics service; failures are reported once per category every ten minutes.
- **Activity.** `activity()` returns the last 200 notable events with exact counts, kept on the device, for a "Recent activity" list and support requests. Never record names or content.

