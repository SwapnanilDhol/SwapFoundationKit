/*****************************************************************************
 * CloudSyncActivityEntry.swift
 * SwapFoundationKit
 *****************************************************************************
 * Copyright (c) 2026 Swapnanil Dhol. All rights reserved.
 *
 * Authors: Swapnanil Dhol <swapnanildhol # gmail.com>
 *
 * Refer to the COPYING file of the official project for license.
 *****************************************************************************/

import Foundation

/// One line of the engine's activity list: when it happened and what, in plain counts.
public struct CloudSyncActivityEntry: Sendable, Codable, Equatable, Identifiable {
    public let id: UUID
    public let date: Date
    /// `CloudSyncEvent.analyticsName`.
    public let kind: String
    /// `CloudSyncEvent.activityDetails`: exact counts, never content.
    public let details: [String: String]

    public init(id: UUID = UUID(), date: Date, kind: String, details: [String: String]) {
        self.id = id
        self.date = date
        self.kind = kind
        self.details = details
    }
}
