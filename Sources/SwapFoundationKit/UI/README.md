# UI

Reusable SwiftUI and UIKit components for buttons, settings, onboarding, pickers, glass effects, aura backgrounds, barcode scanning, pro banners, and app appearance.

## Theme

`SFKTheme` is the shared semantic token surface for SFK controls. The system
theme follows platform colors, Dynamic Type, and accessibility motion settings;
hosts can override it once at the root of a view hierarchy:

```swift
ContentView()
    .sfkTheme(.system.accent(.indigo))
```

Its nested `colors`, `typography`, `spacing`, `radii`, `motion`, and `feedback`
values are public for focused brand overrides. Controls use semantic modifiers
for one-off changes rather than oversized initializers. Buttons with a rendered background (`primary`, `secondary`, and
`destructive`) deterministically choose whichever of white or near-black has
the higher measured contrast against that background in the current light/dark
appearance. Dynamic colors such as `Color.primary` are resolved against that
appearance before the contrast calculation. An explicit `.sfkLabelColor(...)`
always wins. `.sfkTint(...)` controls the background; it never changes the
button's rendering role. Borderless buttons have no background, so they retain
their existing tint/title behavior unless an explicit label color is supplied.
`colors.background` is the general full-screen fill. For grouped `List` and
`Form` containers, use the paired `colors.groupedBackground` and
`colors.groupedRowSurface` tokens. `colors.surface` is the general card, field,
and button fill. The grouped defaults follow `systemGroupedBackground` and
`secondarySystemGroupedBackground`, keeping grouped rows distinct from the
container background in light mode.

In-app feedback lives in the separate FeedbackBuddy package
(https://github.com/SwapnanilDhol/feedback-buddy), not in this kit.

## Public API

### Buttons
| Type | Kind | Description |
|------|------|-------------|
| `SFKButton` | View | Configurable button with loading states, haptics, semantic styles, and platform control sizing |
| `SFKButtonStyle` | enum | `primary`, `secondary`, `borderless`, or `destructive` |
| `SFKButtonAlignment` | enum | Semantic `leading`, `center`, or `trailing` content alignment |
| `SFKCompactButton` | View | Lightweight icon-only, text-only, or icon/text action for toolbars and standalone overlay chrome |
| `SFKCompactButtonChrome` | enum | `toolbar` (system toolbar owns sizing), `glass` (self-contained 35-point minimum circle or growing capsule), `inline` (surface-free icon in a content row), `corner` (small quiet icon for the corner of a card) |
| `SFKCompactButtonType` | enum | Semantic compact-button types, currently `.close` (X symbol and Close accessibility label) |
| `SFKTheme.Feedback.Style` | enum | Shared none/light/medium/heavy feedback policy for buttons and chips |

### Text Fields
| Type | Kind | Description |
|------|------|-------------|
| `SFKTextField` | View | Consistent single-line, multiline, or secure input with semantic keyboard configuration, focus binding, accessories, supporting copy, and validation |
| `SFKTextFieldStatus` | enum | Normal, error, and success presentation states |
| `SFKTextFieldInputOptions` | struct | Standard, email, or password keyboard/content-type and multiline behavior presets |
| `SFKTextFieldAppearance` | struct | Shared colors and layout tokens for host-app theming |

The compact field initializer accepts a title, binding, and optional prompt/icon;
use `.sfkInput(.email)`, `.sfkFocused(_:)`, `.sfkStatus(_:)`,
`.sfkTrailingAction(...)`, or `.sfkAppearance(...)` for focused variations.

### Chips
| Type | Kind | Description |
|------|------|-------------|
| `SFKChip` | View | Capsule-shaped action chip with primary and secondary hierarchy |
| `SFKChipStyle` | enum | `primary` or `secondary` action-chip emphasis |
| `SFKBadge` | View | Non-interactive capsule status label (PRO, TODAY, PAUSED), tinted or neutral |
| `SFKSelectableChip` | View | State-driven selectable chip with glass effect, theme feedback, and stroke |
| `SFKMenuChip` | View | Chip-styled label that presents a native SwiftUI `Menu` |
| `SFKChipFlowLayout` | Layout | Wrapping flex-flow layout for chip clouds |

### Number Pad
| Type | Kind | Description |
|------|------|-------------|
| `SFKNumberPad` | View | Fixed-style 3-column amount-entry keypad (`1`-`9`, `.`, `0`, backspace) |
| `SFKNumberPadButton` | View | Single glass keypad key with the shared haptic and system-sound feedback |
| `SFKNumberPadInput` | enum | Keypad key identity (`.one`...`.nine`, `.period`, `.zero`, `.backspace`) |
| `SFKAmountInput` | struct | Amount-string value type applying the shared digit/decimal-separator/backspace editing rules |
| `SFKAmountInput.TextField` | View | Decimal-pad amount field that shows thousands separators as each key is pressed; takes `isFocused:` instead of `.focused(_:)` |

### Settings
| Type | Kind | Description |
|------|------|-------------|
| `SFKSettingsScreen` | View | Typed `Form` shell with navigation title and shared theme tint |
| `SFKSettingsSection` | View | Result-builder section with optional title and footer |
| `SFKSettingsRow` | View | Tappable row with icon, title, subtitle, and optional value/chevron modifiers |
| `SFKSettingsToggle` | View | Binding-backed native switch row |
| `SFKSettingsPicker<Value>` | View | Generic binding-backed native menu picker |
| `SFKSettingsBindingRow<Value>` | View | Typed value row that delegates editing to a host action |

### Onboarding
| Type | Kind | Description |
|------|------|-------------|
| `AppFooterView<Primary, Secondary>` | View | Safe-area-aware action footer accepting caller-supplied buttons, with stacked or side-by-side layout and material or solid background |
| `SFKSegmentedProgress` | View | Capsule-style step progress indicator with a configurable expanded current segment |
| `View.sfkFlowTitleStyle()` and siblings | modifiers | Rounded flow typography: title, subtitle, card title, card body, chip (`SFKTypography.swift`) |
| `SFKCard` | View | Card container with icon, background, padding |

### Pickers
| Type | Kind | Description |
|------|------|-------------|
| `SFKColorPickerSheet` | View | Binding-backed hosted color picker with presets, custom color, preview, and explicit apply |
| `SFKColorPickerSheet.Configuration` | struct | Focused title, prompt, preset, opacity, and apply-button options |
| `PhotoPicker` | class | UIKit PHPicker wrapper delivering a selected image through a closure |
| `SFKPhotoPicker` | View | SwiftUI PHPicker wrapper writing a selected image to a binding and optional closure |
| `SFKItemPickerView<Item>` | View | Typed searchable picker with optional multi-selection, toolbar, empty, context, and swipe actions |
| `SFKItemPickerConfiguration<Item>` | struct | Typed labels/actions and focused picker presentation options |
| `SFKPickableItem` | protocol | Item model: id, icon, title, subtitle, optional badge, optional icon tint |
| `SFKPickableItemIconKind` | enum | Icon source: image, SF Symbol, text, none |
| `SFKItemPickerToolbarAction` | struct | Navigation bar action rendered by the picker |
| `SFKItemPickerItemAction` | struct | Row-level context-menu or swipe action |

### Effects
| Type | Kind | Description |
|------|------|-------------|
| `TopAuraBackground` | View | Layered radial + linear gradient background with explicit visual tuning |
| `SFKAuraLayer` | View | Accessibility-gated aura glow (respects reduce motion) |
| `SFKAuraGlowBackground` | View | Full-screen atmospheric glow wrapping content; omitted color follows `SFKTheme.colors.accent` |

### Glass
| Type | Description |
|------|-------------|
| `.sfkGlass(material:tint:isInteractive:shape:)` | Liquid Glass for a custom control or surface with a pre-iOS-26 fallback. Buttons should use `SFKButtonStyle`. |
| `SFKGlassMaterial` | `.regular` for standard legibility or `.clear` over rich media |
| `SFKGlassShape` | `.roundedRectangle(cornerRadius:style:)` / `.capsule` / `.circle` |

### Other
| Type | Kind | Description |
|------|------|-------------|
| `BarcodeScannerScreen` | View | Full live camera barcode scanner |
| `BarcodeScannerConfiguration` | struct | Scanner configuration |
| `BarcodeScannerResult` | struct | Scan result payload |
| `SFKProBannerView` | View | Pro upgrade banner |
| `AlertPresenter` | enum | Main-actor UIKit alert, confirmation, action-sheet, and text-input presenter |
| `AlertAction` / `AlertActionStyle` | model | Typed action title, handler, and semantic role |
| `SFKAppearanceManager` | enum | Global rounded UIKit typography, plus `applyRoundedFonts(to:)` to re-patch a live `UINavigationBar` / `UINavigationItem` after SwiftUI replaces its appearances |
| `SFKRoundedHostingController` | class | `UIHostingController` with `.fontDesign(.rounded)` that re-applies rounded navigation fonts across the appear/layout lifecycle |
| `SFKEmptyStateView` | View | Icon, title, message, and optional action for empty lists and screens |
| `SFKAppPromotion` | struct | A promoted app: App Store ID, URL scheme, campaign-tagged App Store URL |
| `SFKAppPromotionCard` | View | Dismissible card advertising another app |
| `SFKAppStorePresenter` | enum | Presents the App Store overlay for a promotion, falling back to opening the App Store page |
| `SFKRemoteBanner` | struct | A banner from a hosted JSON file: copy, action, date window, audience (plan, app version, region, language), localizations |
| `SFKRemoteBannerService` | class | Fetches and caches the banner file, picks the banner for this install, and remembers impressions and dismissals per banner id |
| `SFKRemoteBannerCard` | View | Dismissible card for a remote banner |

## Quick Examples

```swift
// Theme-aware semantic action
SFKButton("Continue", role: .primary) {
    nextStep()
}
.sfkIcon("arrow.right")
.sfkLoading(isSaving)
.sfkAlignment(.leading)

// Automatic label contrast: the label always contrasts with the resolved fill.
SFKButton("Continue", role: .primary) { nextStep() }
    .sfkTint(.primary)

// Explicit label color always takes precedence over automatic contrast.
SFKButton("Continue", role: .primary) { nextStep() }
    .sfkTint(.black)
    .sfkLabelColor(.yellow)

// Secondary action
SFKButton("Filters", role: .secondary) {
    showFilters()
}

// Borderless text or icon action
SFKButton("Not now", role: .borderless) {
    skip()
}
.sfkFullWidth(false)

// Compact inline action
SFKButton("Edit", role: .secondary) {
    editItem()
}
.sfkFullWidth(false)

// Trailing content — an optional icon moves after the text
SFKButton("Continue", role: .primary) {
    nextStep()
}
.sfkIcon("arrow.right")
.sfkAlignment(.trailing)

// Semantic text input with inline validation
SFKTextField(
    "Email",
    text: $email,
    prompt: "you@example.com",
    leadingSystemImage: "envelope"
)
.sfkInput(.email)
.sfkOnSubmit(submitEmail)
.sfkStatus(isEmailValid ? .normal : .error("Enter a valid email."))

// Composer-style multiline input
SFKTextField(
    "Message",
    text: $message,
    prompt: "Describe your transaction"
)
.sfkInput(.init(axis: .vertical, lineLimit: 1...6))

// Action chips
SFKChipFlowLayout(spacing: 8) {
    SFKChip("Recommended", leadingIconName: "star.fill", controlSize: .small, style: .primary) {
        applyRecommendation()
    }
    SFKChip("Edit", leadingIconName: "pencil", controlSize: .small, style: .secondary) {
        editItem()
    }
}

// Close / dismiss
// The semantic type supplies the X symbol and Close accessibility label.
SFKCompactButton(type: .close) {
    dismiss()
}

// Generic icon-only controls require an explicit symbol and accessible name.
SFKCompactButton(
    systemImage: "chevron.left",
    accessibilityLabel: "Back",
    chrome: .toolbar
) {
    navigateBack()
}

// Standalone controls default to self-contained glass chrome.
SFKCompactButton(systemImage: "ellipsis", accessibilityLabel: "More") {
    showMoreActions()
}

// Over full-bleed content (previews, camera chrome), the surface is at least 35x35.
SFKCompactButton(systemImage: "camera", accessibilityLabel: "Camera") {
    dismiss()
}

// Text-only and icon/text labels grow into capsules with Dynamic Type.
SFKCompactButton("Edit", chrome: .glass) {
    editItem()
}
SFKCompactButton("Edit", systemImage: "pencil", chrome: .glass) {
    editItem()
}

// Close can use the same standalone glass chrome as other compact buttons.
SFKCompactButton(type: .close, chrome: .glass) {
    dismiss()
}

// Over a colored swatch — match icon to surface contrast.
SFKCompactButton(
    systemImage: "xmark",
    accessibilityLabel: "Close",
    foreground: swatch.contrastingColor
) {
    dismiss()
}

// Number Pad
SFKNumberPad { input in
    viewModel.applyNumberPadInput(input)
}

// Inside the ViewModel: SFKAmountInput applies the shared keypad rules to a
// plain amount string. It does not parse to Double or validate; keep that
// (and the decimal separator, usually from a NumberFormatter) in the host.
func applyNumberPadInput(_ input: SFKNumberPadInput) {
    var amount = SFKAmountInput(text: amountValueString, maxIntegerDigits: 9)
    amount.apply(input, decimalSeparator: decimalSeparator)
    amountValueString = amount.text
}

// Amount text field with live thousands separators ("1 000 000" in Czech).
// UIKit-backed, so focus goes through `isFocused` rather than `.focused(_:)`.
SFKAmountInput.TextField(
    "0",
    text: $viewModel.amountText,
    isFocused: $isAmountFocused,
    locale: .current,
    font: .roundedSystemFont(ofSize: 48, weight: .bold)
)
// Before parsing: SFKAmountInput.ungrouped(viewModel.amountText, locale: .current)

// Settings
SFKSettingsScreen(navigationTitle: "Settings") {
    SFKSettingsSection("Preferences") {
        SFKSettingsToggle("Notifications", isOn: $notificationsEnabled)
        SFKSettingsRow("Privacy Policy", systemImage: "hand.raised") {
            openPrivacyPolicy()
        }
        DatePicker("Reminder date", selection: $reminderDate, displayedComponents: .date)
    }
}

// Onboarding
SFKSegmentedProgress(
    currentStep: 2,
    totalSteps: 5,
    currentSegmentWidthMultiplier: 1.75
)
SFKChipFlowLayout(spacing: 8) {
    ForEach(items) { item in
        SFKSelectableChip(item.label, icon: item.icon, isSelected: item.isSelected) { select(item) }
    }
}

// Item Picker
SFKItemPickerView(
    "Currency",
    items: Currency.sortedAllCases,
    selection: $selectedCurrency,
    label: { $0.rawValue }
)

// Color Picker
SFKColorPickerSheet(
    selection: $selectedColor,
    configuration: .init(
        promptTitle: "Choose an account color",
        promptMessage: "Pick a color that makes this account easy to spot."
    )
)

// Item list with row actions
SFKItemPickerView(
    pageTitle: "Accounts",
    items: accounts,
    selection: $selectedAccount,
    configuration: .init(
        actionsProvider: { account in
            [SFKItemPickerItemAction(title: "Delete", systemImage: "trash", role: .destructive, presentation: .swipe) {
                delete(account)
            }]
        }
    ),
    onSelect: { account in edit(account) }
)

// Glass
Text("Hello")
    .padding()
    .sfkGlass(material: .regular, tint: .blue, shape: .capsule)

// Alerts
AlertPresenter.showAlert(title: "Done", message: "Saved successfully")

// Rounded typography: configure once at launch, then host SwiftUI screens in
// SFKRoundedHostingController so the fonts survive SwiftUI's toolbar synthesis.
SFKAppearanceManager.configure()
let controller = SFKRoundedHostingController(rootView: SettingsView())

// App Store review prompt. `reason` identifies the trigger and is logged.
UIApplication.shared.requestReview(reason: "transactionSaved")
```

> Presentation guidance: present `SFKColorPickerSheet` with a medium detent by
> default (`.presentationDetents([.medium])`). Choose a larger or full-height
> detent only when the content or accessibility requirements genuinely need it.

### UIKit Extensions
| File | Description |
|------|-------------|
| `UIColor+.swift` | Hex init/output, RGB/HSBA components, luminance, contrast, gradients |
| `UIImage+.swift` | Aspect-fit resizing |
| `UIView+Layout.swift` | DSL: `anchor()`, `fillSuperview()`, `centerInSuperview()` |
| `UIView+Hierarchy.swift` | `addSubviews()`, `allSubViewsOf()`, `removeAllSubviews()` |
| `UIViewController+.swift` | Child VC management, top-most/root traversal |
| `UIApplication+SafeArea.swift` | Safe area inset shortcuts |
| `CGTypes+Extensions.swift` | CGPoint/CGSize/CGRect/CGVector/UIEdgeInsets math |
| `CALayer+PixelSampling.swift` | `pickColor(at:)` reads the color at a point in a layer |

`UIApplication+.swift` (`topViewController()`, `foregroundKeyWindow`, `foregroundActiveScene`,
`endEditing()`, `requestReview(reason:)`) sits directly in `UI/`.

## Source Files

- `Buttons/` — SFKButton, SFKCompactButton, and semantic styles
- `TextField/` — SFKTextField, validation states, focus synchronization, and appearance tokens
- `ColorPicker/` — SFKColorPickerSheet and its binding-backed Configuration
- `Settings/` — typed screen/section/row/toggle/picker views
- `Chips/` — Primary and secondary action chips
- `NumberPad/` — SFKNumberPad, SFKNumberPadButton, SFKNumberPadInput, SFKAmountInput, and SFKAmountInput.TextField
- `Onboarding/` — Selectable chips, flow layout, progress, typography, and cards
- `ItemPicker/` — typed view/configuration and item/action models
- `Effects/` — Aura layer, glow background, top aura
- `SwiftUIExtensions/` — Glass button modifiers, availability-safe scroll edge effects (`sfkSoftScrollEdgeEffect`, `sfkHiddenScrollEdgeEffect`; no-op below iOS 26)
- `UIKitExtensions/` — 8 files covering UIColor, UIImage, UIView, CALayer, etc.
- `AppPromotion/` — SFKAppPromotion, SFKAppPromotionCard, SFKAppStorePresenter
- `RemoteBanner/` — SFKRemoteBanner, SFKRemoteBannerService, SFKRemoteBannerCard
- `EmptyState/` — SFKEmptyStateView
- `BarcodeScanner/` — BarcodeScannerScreen, view, configuration
- `ProBanner/` — SFKProBannerView
- `AlertPresenter.swift` — Alerts and confirmations
- `PhotoPicker.swift` — PhotoPicker (UIKit) and SFKPhotoPicker (SwiftUI)
- `SFKTheme.swift` — semantic theme tokens
- `SFKAppearanceManager.swift` — UIKit rounded typography
- `SFKRoundedHostingController.swift` — Rounded font hosting controller
- `UIApplication+.swift` — Top view controller, scene/window lookup, review prompt
