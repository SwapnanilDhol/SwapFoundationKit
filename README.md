# SwapFoundationKit

Composable SwiftUI components, semantic design tokens, and opt-in services for iOS development.

Version 4 is a breaking release: features moved into opt-in products and legacy APIs were removed. Read the [v4 migration guide](Docs/migration/v4-simplification-migration-guide.md) before upgrading from 3.x.

## Requirements

- **iOS**: 17.0+
- **macOS**: 14.0+ for the core, Networking, Authentication, Sync, Currency and CloudSync products; the UIKit and SwiftUI components are iOS only
- **Swift**: 5.9+
- **Dependencies (default product)**: none
- **Optional products**: `SwapFoundationKitToast` + [Toast-Swift](https://github.com/BastiaanJansen/Toast-Swift) 2.1.3, and `SwapFoundationKitGoogleMobileAds` + Google Mobile Ads 13.6.0; `SwapFoundationKitOnboarding` (no third-party dependency)

Networking, Authentication, Sync, Media, Currency, RemoteAI, and Firebase
have explicit opt-in products. The Firebase
adapter requires host-owned forwarding handlers; the Firebase SDK is not a dependency
of the default product.

## Installation

```swift
// Package.swift
dependencies: [
    .package(url: "https://github.com/SwapnanilDhol/SwapFoundationKit", from: "4.2.0")
],
targets: [
    .target(name: "YourApp", dependencies: [
        .product(name: "SwapFoundationKit", package: "SwapFoundationKit"),
    ]),
]
```

## Quick Start

```swift
import SwiftUI
import SwapFoundationKit

@main
struct MyApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .sfkTheme(.system.accent(.indigo))
        }
    }
}
```

UI needs no SFK startup, App Group, network client, or authentication configuration.
Customize colors, semantic typography, spacing, radii, motion, and feedback through
`SFKTheme`; individual controls can override only what they need. Construct optional
services at your app's composition root when their feature is used.

## Component Catalog

`SwapFoundationKitHost` is an installable iPhone and iPad catalog for browsing SFK's visual components and foundation APIs. It uses the local package directly, so component changes appear in the catalog on the next build.

Open [`SwapFoundationKitHost.xcodeproj`](SwapFoundationKitHost/SwapFoundationKitHost.xcodeproj) in Xcode, select the `SwapFoundationKitHost` scheme and your device, then Run. See the [catalog guide](SwapFoundationKitHost/README.md) for maintenance and installation details.

## Module Index

| Module | Description |
|--------|-------------|
| [Core and infrastructure](Sources/SwapFoundationKit/Core/README.md) | Security/backup in the default product; Networking and Authentication require their own imports |
| [Networking](Sources/SwapFoundationKitNetworking/README.md) | HTTP client, reachability, request contracts, instrumentation |
| [Authentication](Sources/SwapFoundationKitAuthentication/README.md) | App Attest, authenticated sessions, secure transport |
| [Sync](Sources/SwapFoundationKitSync/README.md) | Explicit App Group storage and watch synchronization |
| [CloudSync](Sources/SwapFoundationKitCloudSync/README.md) | Sync of an app's records with the user's private iCloud database (optional product, iOS and macOS) |
| [Media](Sources/SwapFoundationKitMedia/README.md) | Image processing and remote image transport |
| [Remote AI](Sources/SwapFoundationKitRemoteAI/README.md) | Host-configured AI requests over Networking |
| [Firebase](Sources/SwapFoundationKitFirebase/README.md) | Host-handler-injected analytics adapter |
| [Services](Sources/SwapFoundationKit/Services/README.md) | Haptics, logging, analytics, defaults, deeplinks, files, location, pro gating, notifications (Toast is an opt-in product) |
| [UI](Sources/SwapFoundationKit/UI/README.md) | Buttons, text fields, settings, onboarding, pickers, glass, aura, barcode, alerts, appearance |
| [Extensions](Sources/SwapFoundationKit/Extensions/README.md) | Date, String, Number, Collection, Bundle, URL, FileManager, Result, Data, JSON, async collections |
| [Utilities](Sources/SwapFoundationKit/Utilities/README.md) | Persistent TTL storage, debounce/throttle, environment detection, launch arguments |
| [Currency](Sources/SwapFoundationKitCurrency/Currency/README.md) | 58 currencies with flags/symbols, formatting, sorting, exchange rates |
| [ImageProcessor](Sources/SwapFoundationKitMedia/ImageProcessor/README.md) | Image resize, filters, caching, JPEG compression |
| [ItemSync](Sources/SwapFoundationKitSync/ItemSync/README.md) | App Group data sync for widgets and extensions |
| [WatchSync](Sources/SwapFoundationKitSync/WatchSync/README.md) | Type-safe Watch Connectivity transport |
| [Protocols](Sources/SwapFoundationKit/Protocols/README.md) | Coordinator, ValueDefaultProvider, AppMetaData |
| [Ads](Sources/SwapFoundationKitGoogleMobileAds/README.md) | Google Mobile Ads integration (optional product) |
| [Toast](Sources/SwapFoundationKitToast/README.md) | Toast presentation (optional product) |
| [Onboarding](Sources/SwapFoundationKitOnboarding/README.md) | Full-screen onboarding/wizard layout for iPhone, iPad and iPhone Duo: two panes or a fold-aware column, step, footer and selection containers (optional product) |

## Localization

SwapFoundationKit ships no string catalog. Its user-facing copy (`Text("…")` literals, `LocalizedStringKey` parameters, and `String(localized:)` defaults such as `"Cancel"` or `"Settings"`) resolves against the **host app's main bundle**, so translations live in the app's own `Localizable.xcstrings`.

Xcode only extracts keys from the app's own sources, so add the package keys to your catalog by hand and translate them there. Interpolated strings use format keys — for example `"\(count) Selected"` becomes the key `%lld Selected`. Any key you leave out falls back to English.

Strings you pass into components that take a `String` (`SFKButton`, `SFKTextField`, `AlertPresenter`, …) are shown as-is, so localize them before passing them in.

## Documentation

| Resource | Description |
|----------|-------------|
| [Docs/README.md](Docs/README.md) | Documentation index |
| [Docs/capabilities.yaml](Docs/capabilities.yaml) | Agent-first feature discovery catalog |
| [Docs/migration/catalog.yaml](Docs/migration/catalog.yaml) | Audit catalog for host-app overlap detection |
| [Docs/migration/migration-guide.md](Docs/migration/migration-guide.md) | Step-by-step migration guide |
| [Docs/guides/](Docs/guides/) | In-depth guides (ads, onboarding, settings, chips) |

## Agent Workflow

For LLM agents working with this package:

| File | Purpose |
|------|---------|
| [AGENTS.md](AGENTS.md) | Package-traveling workflow document |
| [SKILL.md](SKILL.md) | Environment-specific trigger + quick lookup |
| [Docs/capabilities.yaml](Docs/capabilities.yaml) | Check SFK before building host-app features |
| [Docs/development/feature-discovery.md](Docs/development/feature-discovery.md) | Feature discovery workflow |

## Architecture

- **Protocol-Oriented**: Easy to implement, test, and extend
- **Modern Swift**: async/await, actors, Swift concurrency
- **Modular**: clearly bounded core modules plus explicit opt-in products
- **SFK prefix**: Public UI types use `SFK` prefix; protocols and services do not

## Support

- **Issues**: [GitHub Issues](https://github.com/SwapnanilDhol/SwapFoundationKit/issues)
- **Discussions**: [GitHub Discussions](https://github.com/SwapnanilDhol/SwapFoundationKit/discussions)

---

**Made with ❤️ by [Swapnanil Dhol](https://github.com/SwapnanilDhol)**
