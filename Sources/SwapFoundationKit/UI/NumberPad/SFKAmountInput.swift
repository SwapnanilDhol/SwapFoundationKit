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

#if canImport(UIKit)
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
/// For a typed amount, ``SFKAmountInput/TextField`` shows the locale's
/// thousands separators as each key is pressed, using
/// ``grouped(_:locale:)``; ``ungrouped(_:locale:)`` takes them out again
/// before parsing. Both take the locale from the caller.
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
    /// For an amount being typed, use ``SFKAmountInput/TextField``, which
    /// applies this on every key press. Regrouping a SwiftUI `TextField`'s
    /// text from `onChange` can drop a digit typed before the regrouped
    /// text is written back, and regrouping in the bound property's `didSet`
    /// doesn't redraw the field.
    ///
    /// ```swift
    /// Text(SFKAmountInput.grouped(viewModel.amountValueString, locale: .current))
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

// MARK: - Text field edits

extension SFKAmountInput {
    /// Text and cursor after one edit to a grouped amount field.
    struct FieldEdit: Equatable {
        /// The regrouped text the field shows.
        let text: String
        /// Cursor position as a UTF-16 offset into `text`.
        let cursor: Int
    }

    /// Applies one text-field edit (typing, pasting or deleting `range`) to
    /// grouped amount text and regroups the result for `locale`.
    ///
    /// The cursor stays after the same digit it followed before regrouping.
    /// Deleting nothing but a thousands separator also deletes the digit in
    /// front of it, since the separator would otherwise come straight back.
    static func fieldEdit(
        _ text: String,
        replacing range: NSRange,
        with replacement: String,
        locale: Locale
    ) -> FieldEdit {
        let original = text as NSString
        guard range.location != NSNotFound, NSMaxRange(range) <= original.length else {
            return FieldEdit(text: text, cursor: original.length)
        }

        let separators = groupingCharacters(locale: locale)
        var editRange = range
        if replacement.isEmpty, range.length > 0, range.location > 0,
           original.substring(with: range).allSatisfy(separators.contains) {
            let previous = original.rangeOfComposedCharacterSequence(at: range.location - 1)
            editRange = NSRange(location: previous.location, length: NSMaxRange(range) - previous.location)
        }

        let edited = original.replacingCharacters(in: editRange, with: replacement) as NSString
        let cursor = editRange.location + (replacement as NSString).length
        let digitsBeforeCursor = edited.substring(to: cursor).filter { !separators.contains($0) }.count
        let regrouped = grouped(edited as String, locale: locale)

        return FieldEdit(
            text: regrouped,
            cursor: utf16Offset(in: regrouped, afterCharacters: digitsBeforeCursor, skipping: separators)
        )
    }

    /// Characters ``ungrouped(_:locale:)`` removes: the locale's thousands
    /// separator and spaces.
    static func groupingCharacters(locale: Locale) -> Set<Character> {
        var characters = spaceSeparators
        if let separator = amountGroupingFormatter(locale: locale).groupingSeparator {
            characters.formUnion(separator)
        }
        return characters
    }

    private static func utf16Offset(
        in text: String,
        afterCharacters count: Int,
        skipping separators: Set<Character>
    ) -> Int {
        guard count > 0 else { return 0 }
        var seen = 0
        var offset = 0
        for character in text {
            offset += character.utf16.count
            guard !separators.contains(character) else { continue }
            seen += 1
            if seen == count { return offset }
        }
        return offset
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
#endif
