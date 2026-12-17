/****************************************************************************
 * SFKButtonRenderingRole.swift
 * SwapFoundationKit
 *****************************************************************************
 * Copyright (c) 2026 Swapnanil Dhol. All rights reserved.
 *
 * Authors: Swapnanil Dhol <swapnanildhol # gmail.com>
 *
 * Refer to the COPYING file of the official project for license.
 *****************************************************************************/

/// The concrete SwiftUI button style selected for an SFK semantic role.
#if canImport(UIKit)
internal enum SFKButtonRenderingRole: Equatable {
    case glassProminent
    case glass
    case borderedProminent
    case bordered
    case plain
}
#endif
