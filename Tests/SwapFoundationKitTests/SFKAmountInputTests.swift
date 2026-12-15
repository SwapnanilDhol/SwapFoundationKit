/****************************************************************************
 * SFKAmountInputTests.swift
 * SwapFoundationKit
 *****************************************************************************
 * Copyright (c) 2026 Swapnanil Dhol. All rights reserved.
 *
 * Authors: Swapnanil Dhol <swapnanildhol # gmail.com>
 *
 * Refer to the COPYING file of the official project for license.
 *****************************************************************************/

import Foundation
import Testing
@testable import SwapFoundationKit

@Suite("SFKAmountInput amount-entry rules")
struct SFKAmountInputTests {

    @Test("Backspace on an empty string is a no-op")
    func backspaceOnEmptyIsNoOp() {
        var amount = SFKAmountInput()
        amount.apply(.backspace, decimalSeparator: ".")

        #expect(amount.text == "")
        #expect(amount.isEmpty)
    }

    @Test("Backspace removes the last character")
    func backspaceRemovesLastCharacter() {
        var amount = SFKAmountInput(text: "12.5")
        amount.apply(.backspace, decimalSeparator: ".")

        #expect(amount.text == "12.")
    }

    @Test("A period on an empty string seeds a leading zero")
    func periodOnEmptySeedsLeadingZero() {
        var amount = SFKAmountInput()
        amount.apply(.period, decimalSeparator: ".")

        #expect(amount.text == "0.")
    }

    @Test("A second period is ignored")
    func secondPeriodIsIgnored() {
        var amount = SFKAmountInput(text: "1.5")
        amount.apply(.period, decimalSeparator: ".")

        #expect(amount.text == "1.5")
    }

    @Test("Fraction digits are capped at two")
    func fractionDigitsAreCappedAtTwo() {
        var amount = SFKAmountInput(text: "1.23")
        amount.apply(.four, decimalSeparator: ".")

        #expect(amount.text == "1.23")
    }

    @Test("A digit typed on a lone leading zero replaces it")
    func digitReplacesLeadingZero() {
        var amount = SFKAmountInput(text: "0")
        amount.apply(.five, decimalSeparator: ".")

        #expect(amount.text == "5")
    }

    @Test("Integer digits are capped when a limit is set")
    func integerDigitsAreCappedAtLimit() {
        var amount = SFKAmountInput(text: "123456789", maxIntegerDigits: 9)
        amount.apply(.one, decimalSeparator: ".")

        #expect(amount.text == "123456789")
    }

    @Test("A nil integer digit cap allows unlimited integer digits")
    func nilCapAllowsUnlimitedIntegerDigits() {
        var amount = SFKAmountInput(text: "123456789", maxIntegerDigits: nil)
        amount.apply(.one, decimalSeparator: ".")

        #expect(amount.text == "1234567891")
    }

    @Test("A comma-decimal locale separator is honored end to end")
    func commaDecimalSeparatorIsHonored() {
        var amount = SFKAmountInput()
        for input in [.one, .two, .three, .period, .five, .zero] as [SFKNumberPadInput] {
            amount.apply(input, decimalSeparator: ",")
        }

        #expect(amount.text == "123,50")
    }

    @Test("The keypad builds the same string as manual entry across a mixed sequence")
    func mixedSequenceMatchesManualEntry() {
        var amount = SFKAmountInput(maxIntegerDigits: 9)
        // "7" is dropped: two fraction digits already follow the separator.
        // The trailing backspace then removes the "0" from "12.50".
        for input in [.one, .two, .period, .five, .zero, .seven, .backspace] as [SFKNumberPadInput] {
            amount.apply(input, decimalSeparator: ".")
        }

        #expect(amount.text == "12.5")
    }

    @Test("isValidInput accepts digits and a period, rejects other characters")
    func isValidInputAcceptsDigitsAndPeriod() {
        #expect(SFKNumberPadInput.isValidInput("123.45"))
        #expect(!SFKNumberPadInput.isValidInput("12a.45"))
        #expect(!SFKNumberPadInput.isValidInput("12,45"))
    }
}

@Suite("SFKAmountInput thousands separators")
struct SFKAmountInputGroupingTests {
    private let czech = Locale(identifier: "cs_CZ")
    private let englishCzechia = Locale(identifier: "en_CZ")
    private let usEnglish = Locale(identifier: "en_US")
    private let indianEnglish = Locale(identifier: "en_IN")
    private let german = Locale(identifier: "de_DE")

    @Test("Czech groups with no-break spaces")
    func czechGroupsWithSpaces() {
        #expect(SFKAmountInput.grouped("1000000", locale: czech) == "1\u{00A0}000\u{00A0}000")
        #expect(SFKAmountInput.grouped("1000000", locale: englishCzechia) == "1\u{00A0}000\u{00A0}000")
    }

    @Test("US English, Indian English and German use their own separators and group sizes")
    func otherLocalesUseTheirOwnSeparators() {
        #expect(SFKAmountInput.grouped("1000000", locale: usEnglish) == "1,000,000")
        #expect(SFKAmountInput.grouped("1000000", locale: indianEnglish) == "10,00,000")
        #expect(SFKAmountInput.grouped("1000000", locale: german) == "1.000.000")
    }

    @Test("Short amounts and the empty string are unchanged")
    func shortAmountsAreUnchanged() {
        #expect(SFKAmountInput.grouped("", locale: usEnglish) == "")
        #expect(SFKAmountInput.grouped("0", locale: usEnglish) == "0")
        #expect(SFKAmountInput.grouped("999", locale: usEnglish) == "999")
    }

    @Test("Typing or deleting a digit regroups the whole number")
    func typingRegroups() {
        #expect(SFKAmountInput.grouped("1,0000", locale: usEnglish) == "10,000")
        #expect(SFKAmountInput.grouped("10,00", locale: usEnglish) == "1,000")
        #expect(SFKAmountInput.grouped("1\u{00A0}0000", locale: czech) == "10\u{00A0}000")
    }

    @Test("The fraction part is kept as typed, including a trailing separator")
    func fractionIsKeptAsTyped() {
        #expect(SFKAmountInput.grouped("1000.", locale: usEnglish) == "1,000.")
        #expect(SFKAmountInput.grouped("1000.50", locale: usEnglish) == "1,000.50")
        #expect(SFKAmountInput.grouped("1000000,5", locale: czech) == "1\u{00A0}000\u{00A0}000,5")
        #expect(SFKAmountInput.grouped("1000,05", locale: german) == "1.000,05")
    }

    @Test("Grouping twice gives the same string")
    func groupingIsIdempotent() {
        for text in ["1234567.8", "12", "0.", "100000"] {
            let once = SFKAmountInput.grouped(text, locale: usEnglish)
            #expect(SFKAmountInput.grouped(once, locale: usEnglish) == once)
        }
    }

    @Test("Text that isn't a plain amount is unchanged")
    func nonAmountsAreUnchanged() {
        #expect(SFKAmountInput.grouped("abc", locale: usEnglish) == "abc")
        #expect(SFKAmountInput.grouped("1.2.3", locale: usEnglish) == "1.2.3")
        #expect(SFKAmountInput.grouped(".5", locale: usEnglish) == ".5")
        #expect(SFKAmountInput.grouped("1000.5a", locale: usEnglish) == "1000.5a")
        #expect(SFKAmountInput.grouped(String(repeating: "9", count: 31), locale: usEnglish)
            == String(repeating: "9", count: 31))
    }

    @Test("A locale with non-Latin digits leaves typed Latin digits alone")
    func nonLatinDigitLocalesAreUnchanged() {
        let arabic = Locale(identifier: "ar_SA")
        #expect(SFKAmountInput.grouped("1000000", locale: arabic) == "1000000")
    }

    @Test("Ungrouping removes separators and spaces but keeps the decimal separator")
    func ungroupingRemovesSeparators() {
        #expect(SFKAmountInput.ungrouped("1,000,000.5", locale: usEnglish) == "1000000.5")
        #expect(SFKAmountInput.ungrouped("10,00,000", locale: indianEnglish) == "1000000")
        #expect(SFKAmountInput.ungrouped("1.000.000,5", locale: german) == "1000000,5")
        #expect(SFKAmountInput.ungrouped("1\u{00A0}000\u{202F}000 ,5", locale: czech) == "1000000,5")
    }

    @Test("Grouped text parses back to the same number")
    func groupedTextRoundTrips() {
        for locale in [czech, englishCzechia, usEnglish, indianEnglish, german] {
            let formatter = NumberFormatter()
            formatter.numberStyle = .decimal
            formatter.locale = locale
            let decimalSeparator = formatter.decimalSeparator ?? "."
            let grouped = SFKAmountInput.grouped("1234567\(decimalSeparator)89", locale: locale)
            let parsed = formatter.number(from: SFKAmountInput.ungrouped(grouped, locale: locale))
            #expect(parsed?.doubleValue == 1_234_567.89, "\(locale.identifier): \(grouped)")
        }
    }
}

@Suite("SFKAmountInput text field edits")
struct SFKAmountInputFieldEditTests {
    private let czech = Locale(identifier: "cs_CZ")
    private let usEnglish = Locale(identifier: "en_US")
    private let indianEnglish = Locale(identifier: "en_IN")

    private func edit(
        _ text: String,
        _ location: Int,
        _ length: Int,
        _ replacement: String,
        _ locale: Locale
    ) -> SFKAmountInput.FieldEdit {
        SFKAmountInput.fieldEdit(
            text,
            replacing: NSRange(location: location, length: length),
            with: replacement,
            locale: locale
        )
    }

    @Test("Typing each digit of 1000000 regroups as it goes")
    func typingRegroupsEachKey() {
        var text = ""
        for digit in "1000000" {
            let result = edit(text, (text as NSString).length, 0, String(digit), czech)
            #expect(result.cursor == (result.text as NSString).length)
            text = result.text
        }
        #expect(text == "1\u{00A0}000\u{00A0}000")
    }

    @Test("The decimal part is typed after the grouped whole number")
    func decimalPartIsKept() {
        let comma = edit("25\u{00A0}000", 6, 0, ",", czech)
        #expect(comma.text == "25\u{00A0}000,")
        let five = edit(comma.text, comma.cursor, 0, "5", czech)
        #expect(five == SFKAmountInput.FieldEdit(text: "25\u{00A0}000,5", cursor: 8))
    }

    @Test("A digit typed in the middle keeps the cursor after it")
    func middleInsertKeepsCursor() {
        // "1|,000" + "5" -> "15,000" with the cursor after the 5.
        #expect(edit("1,000", 1, 0, "5", usEnglish) == SFKAmountInput.FieldEdit(text: "15,000", cursor: 2))
        // "12,3|45" + "9" -> "123,945" with the cursor after the 9.
        #expect(edit("12,345", 4, 0, "9", usEnglish) == SFKAmountInput.FieldEdit(text: "123,945", cursor: 5))
    }

    @Test("Backspace removes a digit and regroups")
    func backspaceRegroups() {
        #expect(edit("1,000", 4, 1, "", usEnglish) == SFKAmountInput.FieldEdit(text: "100", cursor: 3))
        #expect(edit("10,000", 1, 1, "", usEnglish) == SFKAmountInput.FieldEdit(text: "1,000", cursor: 1))
    }

    @Test("Backspace over a separator removes the digit in front of it")
    func backspaceOverSeparatorRemovesDigit() {
        #expect(edit("12,345", 2, 1, "", usEnglish) == SFKAmountInput.FieldEdit(text: "1,345", cursor: 1))
        #expect(edit("12\u{00A0}345", 2, 1, "", czech) == SFKAmountInput.FieldEdit(text: "1\u{00A0}345", cursor: 1))
    }

    @Test("Pasting a whole amount groups it in the locale's sizes")
    func pasteIsGrouped() {
        #expect(edit("", 0, 0, "1000000", indianEnglish) == SFKAmountInput.FieldEdit(text: "10,00,000", cursor: 9))
    }

    @Test("Replacing a selection regroups the result")
    func selectionReplacement() {
        // Select "000" in "1,000" and type "5" -> "15".
        #expect(edit("1,000", 2, 3, "5", usEnglish) == SFKAmountInput.FieldEdit(text: "15", cursor: 2))
    }

    @Test("An out-of-range edit leaves the text alone")
    func outOfRangeEditIsIgnored() {
        #expect(edit("100", 5, 1, "1", usEnglish) == SFKAmountInput.FieldEdit(text: "100", cursor: 3))
    }
}
