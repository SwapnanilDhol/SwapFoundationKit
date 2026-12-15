/****************************************************************************
 * SFKAmountInput.swift
 * SwapFoundationKit
 *****************************************************************************
 * Copyright (c) 2026 Swapnanil Dhol. All rights reserved.
 *
 * Authors: Swapnanil Dhol <swapnanildhol # gmail.com>
 *
 * Refer to the COPYING file of the official project for license.
 *****************************************************************************/

import Foundation

/// A plain-text amount string plus the exact editing rules a
/// ``SFKNumberPad`` keypad applies to it.
///
/// `SFKAmountInput` owns nothing but the string being typed. It does not
/// parse the string into a `Double`, does not know about currencies, and does
/// not know about a host app's own locale/`NumberFormatter` setup for
/// validation or display, because those have diverged slightly between host
/// apps and are out of scope for what the keypad itself guarantees. Callers
/// pass in the decimal separator they already compute (typically from their
/// own `NumberFormatter`), so this type never has to choose a locale.
///
/// For a system `TextField`, ``grouped(_:locale:)`` adds the locale's
/// thousands separators while the amount is typed (the
/// `sfkGroupsAmountText(_:locale:)` view modifier applies it), and
/// ``ungrouped(_:locale:)`` takes them out again before parsing. Both take
/// the locale from the caller.
///
/// ## Usage
/// ```swift
/// @Published var amountValueString: String = ""
///
/// func applyNumberPadInput(_ input: SFKNumberPadInput) {
///     var amount = SFKAmountInput(text: amountValueString, maxIntegerDigits: 9)
///     amount.apply(input, decimalSeparator: decimalSeparator)
///     amountValueString = amount.text
/// }
/// ```
public struct SFKAmountInput: Equatable, Sendable {
    /// The current amount string, e.g. `"12.5"`.
    public private(set) var text: String

    /// The maximum number of digits allowed before the decimal separator.
    /// `nil` means unlimited, matching hosts that never capped the integer
    /// part.
    public var maxIntegerDigits: Int?

    public init(text: String = "", maxIntegerDigits: Int? = nil) {
        self.text = text
        self.maxIntegerDigits = maxIntegerDigits
    }

    /// Whether the amount string has no characters yet.
    public var isEmpty: Bool { text.isEmpty }

    /// Applies one keypad input using the shared amount-entry rules:
    /// - Backspace removes the last character, or does nothing on an empty string.
    /// - A period is ignored if the string already contains the decimal separator;
    ///   otherwise it is appended, seeding a leading `"0"` first when the string was empty.
    /// - A digit typed while two fraction digits already follow the separator is ignored.
    /// - A digit typed while the string reads exactly `"0"` replaces it instead of appending.
    /// - A digit typed once ``maxIntegerDigits`` integer digits are already present is ignored.
    ///
    /// - Parameters:
    ///   - input: The key that was tapped.
    ///   - decimalSeparator: The separator the host app resolved for the
    ///     current locale (for example from its own `NumberFormatter`).
    @discardableResult
    public mutating func apply(_ input: SFKNumberPadInput, decimalSeparator: String) -> String {
        switch input {
        case .backspace:
            guard !text.isEmpty else { return text }
            text.removeLast()

        case .period:
            guard !text.contains(decimalSeparator) else { return text }
            text = text.isEmpty ? "0\(decimalSeparator)" : text + decimalSeparator

        case .zero, .one, .two, .three, .four, .five, .six, .seven, .eight, .nine:
            appendDigit(input.rawValue, decimalSeparator: decimalSeparator)
        }
        return text
    }

    private mutating func appendDigit(_ digit: String, decimalSeparator: String) {
        if text.contains(decimalSeparator) {
            let parts = text.components(separatedBy: decimalSeparator)
            let fractionalPart = parts.count > 1 ? parts[1] : ""
            guard fractionalPart.count < 2 else { return }
            text += digit
            return
        }

        if text == "0" {
            text = digit
            return
        }

        if let maxIntegerDigits, text.count >= maxIntegerDigits { return }
        text += digit
    }
}

// MARK: - Thousands separators

public extension SFKAmountInput {
    /// Returns `text` with `locale`'s thousands separators in its whole-number
    /// part, for showing an amount in a text field while it is being typed.
    ///
    /// `"1000000"` becomes `"1 000 000"` in Czech, `"1,000,000"` in US English
    /// and `"10,00,000"` in Indian English, using the same `NumberFormatter`
    /// rules as `Double.clean`. Separators already in `text` are
    /// recomputed, so the result stays right after a digit is added or
    /// deleted, and calling this twice gives the same string.
    ///
    /// The fraction part is kept exactly as typed, so `"1000,"` stays
    /// mid-entry as `"1 000,"`. Text that isn't a plain amount in `locale`'s
    /// format (letters, a second decimal separator, a missing whole-number
    /// part, or a locale whose digits aren't 0–9) comes back unchanged.
    ///
    /// Run ``ungrouped(_:locale:)`` on the text before parsing it.
    ///
    /// For a `TextField`, apply it with `sfkGroupsAmountText(_:locale:)`
    /// rather than in the bound property's `didSet`: a `TextField` doesn't
    /// redraw a value changed while it is writing its own edit, so the
    /// separators would only appear after the field is rebuilt.
    ///
    /// ```swift
    /// TextField("0", text: $viewModel.amountText)
    ///     .keyboardType(.decimalPad)
    ///     .sfkGroupsAmountText($viewModel.amountText)
    /// ```
    static func grouped(_ text: String, locale: Locale) -> String {
        let formatter = amountGroupingFormatter(locale: locale)
        let decimalSeparator = formatter.decimalSeparator.flatMap { $0.isEmpty ? nil : $0 } ?? "."
        let parts = ungrouped(text, locale: locale).components(separatedBy: decimalSeparator)

        guard
            parts.count <= 2,
            let integerPart = parts.first,
            !integerPart.isEmpty,
            integerPart.count <= maxGroupableIntegerDigits,
            parts.allSatisfy({ $0.allSatisfy(isASCIIDigit) }),
            let integerValue = Decimal(string: integerPart),
            let groupedInteger = formatter.string(from: integerValue as NSDecimalNumber)
        else {
            return text
        }

        let groupingSeparator = formatter.groupingSeparator ?? ""
        let usesLatinDigits = groupedInteger.allSatisfy {
            isASCIIDigit($0) || groupingSeparator.contains($0)
        }
        guard usesLatinDigits else { return text }

        return parts.count == 2
            ? groupedInteger + decimalSeparator + parts[1]
            : groupedInteger
    }

    /// Returns `text` without `locale`'s thousands separators or any spaces,
    /// so it can be parsed by a `NumberFormatter` or `Double(_:)`.
    ///
    /// `"1 000 000,5"` becomes `"1000000,5"` in Czech. The decimal separator is
    /// left alone.
    static func ungrouped(_ text: String, locale: Locale) -> String {
        var result = text
        if let groupingSeparator = amountGroupingFormatter(locale: locale).groupingSeparator,
           !groupingSeparator.isEmpty {
            result = result.replacingOccurrences(of: groupingSeparator, with: "")
        }
        return String(result.filter { !spaceSeparators.contains($0) })
    }
}

/// Longer whole-number parts are left alone: `Decimal(string:)` rounds past
/// 38 significant digits, which would change what was typed.
private let maxGroupableIntegerDigits = 30

/// Spaces locales use as thousands separators: plain, no-break (`cs_CZ`)
/// and narrow no-break (`fr_FR`).
private let spaceSeparators: Set<Character> = [" ", "\u{00A0}", "\u{202F}"]

private func isASCIIDigit(_ character: Character) -> Bool {
    character.isASCII && character.isWholeNumber
}

private func amountGroupingFormatter(locale: Locale) -> NumberFormatter {
    let formatter = NumberFormatter()
    formatter.numberStyle = .decimal
    formatter.locale = locale
    formatter.usesGroupingSeparator = true
    formatter.maximumFractionDigits = 0
    return formatter
}
