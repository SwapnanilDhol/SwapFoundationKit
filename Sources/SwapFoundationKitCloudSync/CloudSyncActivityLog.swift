/*****************************************************************************
 * CloudSyncActivityLog.swift
 * SwapFoundationKit
 *****************************************************************************
 * Copyright (c) 2026 Swapnanil Dhol. All rights reserved.
 *
 * Authors: Swapnanil Dhol <swapnanildhol # gmail.com>
 *
 * Refer to the COPYING file of the official project for license.
 *****************************************************************************/

import Foundation

/// The engine's recent activity, kept on the device so an app can show what sync did
/// ("Received 12 changes", "Safety copy made before the first sync") and a support request can
/// include it. Bounded; counts only.
actor CloudSyncActivityLog {
    static let limit = 200
    private let url: URL
    private var entries: [CloudSyncActivityEntry]?

    init(directory: URL) {
        url = directory.appendingPathComponent("activity.json")
    }

    func append(_ event: CloudSyncEvent, at date: Date = Date()) {
        guard event.isNotable else { return }
        var current = load()
        current.append(CloudSyncActivityEntry(date: date, kind: event.analyticsName, details: event.activityDetails))
        if current.count > Self.limit { current.removeFirst(current.count - Self.limit) }
        entries = current
        guard let data = try? JSONEncoder().encode(current) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }

    func load() -> [CloudSyncActivityEntry] {
        if let entries { return entries }
        let loaded = (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode([CloudSyncActivityEntry].self, from: $0) } ?? []
        entries = loaded
        return loaded
    }

    func clear() {
        entries = []
        try? FileManager.default.removeItem(at: url)
    }
}
