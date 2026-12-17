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
- **Local data is never deleted or rewritten by the engine.** The store applies fetched changes and settles every conflict (`resolveConflict`).
- **No silent uploads to another account.** After a sign-out and sign-in, an account switch, or the synced data being deleted from iCloud, the engine stops and reports a `CloudSyncInterruption`. It resumes only after `confirmAndResume()`.
- **Key reset recovery.** If the user's encryption keys are reset, the engine rebuilds the server copy from the device.

## What the app must do

- Add the iCloud (CloudKit) capability with the container, and the remote notifications capability, to each target that syncs.
- Deploy the CloudKit schema: one record type per collection, each with encrypted fields `payload` (Bytes), `version` (Int64) and `modified` (Date/Time).
- Call `recordsDidChange` for local saves and deletes only, never for changes it applied in `apply(_:)`.
- Keep payloads under CloudKit's 1 MB record limit. Large files (receipts, photos) are not handled yet.
- Keep `stateDirectory` local and unique per container.
