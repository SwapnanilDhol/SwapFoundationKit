/****************************************************************************
 * SFKAmountInput+TextField.swift
 * SwapFoundationKit
 *****************************************************************************
 * Copyright (c) 2026 Swapnanil Dhol. All rights reserved.
 *
 * Authors: Swapnanil Dhol <swapnanildhol # gmail.com>
 *
 * Refer to the COPYING file of the official project for license.
 *****************************************************************************/

import SwiftUI

public extension View {
    /// Keeps `locale`'s thousands separators in an amount `TextField` while
    /// it is typed: `"1000000"` shows as `"1 000 000"` in Czech.
    ///
    /// Apply it to the field bound to `text`. Each edit is regrouped with
    /// ``SFKAmountInput/grouped(_:locale:)`` once the field has written it,
    /// which is what lets the field redraw the new separators; regrouping in
    /// the bound property's `didSet` leaves the field showing the ungrouped
    /// text. Parse the text with ``SFKAmountInput/ungrouped(_:locale:)``
    /// first.
    ///
    /// ```swift
    /// TextField("0", text: $viewModel.amountText)
    ///     .keyboardType(.decimalPad)
    ///     .sfkGroupsAmountText($viewModel.amountText)
    /// ```
    func sfkGroupsAmountText(
        _ text: Binding<String>,
        locale: Locale = .autoupdatingCurrent
    ) -> some View {
        onChange(of: text.wrappedValue, initial: true) { _, newValue in
            let grouped = SFKAmountInput.grouped(newValue, locale: locale)
            if grouped != newValue { text.wrappedValue = grouped }
        }
    }
}
