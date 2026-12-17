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

#if canImport(UIKit)
import SwiftUI
import UIKit

public extension SFKAmountInput {
    /// A decimal-pad text field that shows `locale`'s thousands separators
    /// while an amount is typed: `"1000000"` shows as `"1 000 000"` in Czech.
    ///
    /// Every key press is regrouped before the field shows it, and the
    /// cursor stays after the digit it was after. Regrouping a SwiftUI
    /// `TextField` from `onChange` can't do this: a digit typed before the
    /// regrouped text is written back gets dropped. The bound text holds
    /// the grouped string, so run ``SFKAmountInput/ungrouped(_:locale:)`` on
    /// it before parsing.
    ///
    /// The field is UIKit-backed, so SwiftUI's `focused(_:)` doesn't reach
    /// it. Pass `isFocused` instead: setting it to `true` brings the keyboard
    /// up, `false` dismisses it, and it follows taps on the field.
    ///
    /// ## Usage
    /// ```swift
    /// @State private var isAmountFocused = false
    ///
    /// SFKAmountInput.TextField(
    ///     "0",
    ///     text: $viewModel.amountText,
    ///     isFocused: $isAmountFocused,
    ///     locale: .current,
    ///     font: .roundedSystemFont(ofSize: 48, weight: .bold),
    ///     minimumScaleFactor: 0.6
    /// )
    /// .accessibilityIdentifier("amountField")
    ///
    /// // Before parsing:
    /// let raw = SFKAmountInput.ungrouped(viewModel.amountText, locale: .current)
    /// ```
    struct TextField: View {
        private let placeholder: LocalizedStringResource
        private let text: Binding<String>
        private let isFocused: Binding<Bool>?
        private let locale: Locale
        private let font: UIFont
        private let alignment: NSTextAlignment
        private let minimumScaleFactor: CGFloat

        /// - Parameters:
        ///   - placeholder: Shown while the field is empty.
        ///   - text: The amount text, grouped as shown.
        ///   - isFocused: Whether the field has the keyboard. `nil` leaves
        ///     focus to taps alone.
        ///   - locale: Locale whose thousands separators to show.
        ///   - font: The field's font. Fonts from `UIFontMetrics` or
        ///     `preferredFont(forTextStyle:)` follow Dynamic Type.
        ///   - alignment: Horizontal alignment of the text.
        ///   - minimumScaleFactor: How far the font may shrink to fit a long
        ///     amount; `1` never shrinks it.
        public init(
            _ placeholder: LocalizedStringResource,
            text: Binding<String>,
            isFocused: Binding<Bool>? = nil,
            locale: Locale = .autoupdatingCurrent,
            font: UIFont = .preferredFont(forTextStyle: .body),
            alignment: NSTextAlignment = .natural,
            minimumScaleFactor: CGFloat = 1
        ) {
            self.placeholder = placeholder
            self.text = text
            self.isFocused = isFocused
            self.locale = locale
            self.font = font
            self.alignment = alignment
            self.minimumScaleFactor = minimumScaleFactor
        }

        public var body: some View {
            AmountTextFieldRepresentable(
                placeholder: String(localized: placeholder),
                text: text,
                isFocused: isFocused,
                locale: locale,
                font: font,
                alignment: alignment,
                minimumScaleFactor: minimumScaleFactor
            )
            // UITextField centres its line vertically; this puts the
            // field's text baseline where neighbouring `Text` expects it.
            .alignmentGuide(.firstTextBaseline) { baseline(in: $0) }
            .alignmentGuide(.lastTextBaseline) { baseline(in: $0) }
        }

        private func baseline(in dimensions: ViewDimensions) -> CGFloat {
            (dimensions.height - font.lineHeight) / 2 + font.ascender
        }
    }
}

// MARK: - UIKit field

private struct AmountTextFieldRepresentable: UIViewRepresentable {
    let placeholder: String
    let text: Binding<String>
    let isFocused: Binding<Bool>?
    let locale: Locale
    let font: UIFont
    let alignment: NSTextAlignment
    let minimumScaleFactor: CGFloat

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> AmountUITextField {
        let field = AmountUITextField()
        field.delegate = context.coordinator
        field.keyboardType = .decimalPad
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.smartInsertDeleteType = .no
        field.adjustsFontForContentSizeCategory = true
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return field
    }

    func updateUIView(_ field: AmountUITextField, context: Context) {
        context.coordinator.parent = self

        // Only reapply a font the caller changed, so UIKit's own Dynamic
        // Type rescaling isn't undone on every update.
        if context.coordinator.appliedFont != font {
            field.font = font
            context.coordinator.appliedFont = font
        }
        field.placeholder = placeholder
        field.textAlignment = alignment
        field.adjustsFontSizeToFitWidth = minimumScaleFactor < 1
        field.minimumFontSize = font.pointSize * minimumScaleFactor

        let shown = SFKAmountInput.grouped(text.wrappedValue, locale: locale)
        if field.text != shown {
            field.text = shown
        }

        field.wantsFocus = isFocused?.wrappedValue
        field.applyWantedFocus()
    }

    func sizeThatFits(
        _ proposal: ProposedViewSize,
        uiView field: AmountUITextField,
        context: Context
    ) -> CGSize? {
        let intrinsic = field.intrinsicContentSize
        return CGSize(width: proposal.width ?? intrinsic.width, height: intrinsic.height)
    }

    @MainActor
    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: AmountTextFieldRepresentable
        var appliedFont: UIFont?

        init(_ parent: AmountTextFieldRepresentable) {
            self.parent = parent
        }

        func textField(
            _ textField: UITextField,
            shouldChangeCharactersIn range: NSRange,
            replacementString string: String
        ) -> Bool {
            // Apply the edit here and refuse UIKit's own, so the regrouped
            // text and the binding change together, before the next key.
            let edit = SFKAmountInput.fieldEdit(
                textField.text ?? "",
                replacing: range,
                with: string,
                locale: parent.locale
            )
            textField.text = edit.text
            if let position = textField.position(from: textField.beginningOfDocument, offset: edit.cursor) {
                textField.selectedTextRange = textField.textRange(from: position, to: position)
            }
            if parent.text.wrappedValue != edit.text {
                parent.text.wrappedValue = edit.text
            }
            return false
        }

        func textFieldDidBeginEditing(_ textField: UITextField) {
            guard let isFocused = parent.isFocused else { return }
            (textField as? AmountUITextField)?.wantsFocus = true
            if !isFocused.wrappedValue { isFocused.wrappedValue = true }
        }

        func textFieldDidEndEditing(_ textField: UITextField) {
            guard let isFocused = parent.isFocused else { return }
            (textField as? AmountUITextField)?.wantsFocus = false
            if isFocused.wrappedValue { isFocused.wrappedValue = false }
        }
    }
}

/// Becomes or resigns first responder to match `wantsFocus`, waiting until
/// it is in a window and leaving the current SwiftUI update first.
private final class AmountUITextField: UITextField {
    /// `nil` when the caller doesn't manage focus.
    var wantsFocus: Bool?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        applyWantedFocus()
    }

    func applyWantedFocus() {
        guard let wantsFocus, window != nil, wantsFocus != isFirstResponder else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, self.window != nil, self.wantsFocus == wantsFocus else { return }
            if wantsFocus, !self.isFirstResponder {
                self.becomeFirstResponder()
            } else if !wantsFocus, self.isFirstResponder {
                self.resignFirstResponder()
            }
        }
    }
}
#endif
