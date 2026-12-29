# AGENTS.md

Guidance for AI coding agents working in this repository.

## Project Overview

Airwallex iOS SDK - A payment integration SDK for iOS apps supporting card payments, Apple Pay, WeChat Pay, and redirect-based payment methods.

## Build Commands

```bash
# Open workspace (SPM resolves the local Airwallex package automatically)
open Airwallex.xcworkspace

# Build demo app via command line
xcodebuild -workspace Airwallex.xcworkspace -scheme Examples -sdk iphonesimulator -configuration Debug build

# Run unit tests (uses Airwallex.xctestplan)
xcodebuild test -workspace Airwallex.xcworkspace -scheme Examples -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16'
```

## Linting

SwiftLint is configured via `.swiftlint.yml`. A Claude Code hook automatically runs SwiftLint after editing Swift files.

```bash
# Run SwiftLint
swiftlint

# Auto-fix correctable issues
swiftlint --fix
```

Key disabled rules: `force_cast`, `force_try`, `xctfail_message` (common in tests)

## Architecture

### Module Hierarchy

```
Airwallex (umbrella)
    └── AirwallexPaymentSheet (UI components)
            └── AirwallexPayment (payment logic, providers)
                    └── AirwallexCore (networking, models, core types)

AirwallexWeChatPay (standalone, depends on AirwallexCore)
```

### Key Components

**AirwallexCore** (`Airwallex/AirwallexCore/Sources/`)
- Core Swift APIs (`Session`, `PaymentContext`, `SDKTypes`)
- Network layer, models, card validation, analytics/risk integration
- Binary frameworks: `AirwallexRisk.xcframework`, `AirTracker.xcframework`

**AirwallexPayment** (`Airwallex/AirwallexPayment/Sources/`)
- `PaymentContext` - Checkout object. Low-level API integration calls `start*` on it
- `CardProvider`, `ApplePayProvider`, `RedirectProvider` - Payment method implementations
- `Session` - Unified payment session (replaces legacy `AWXOneOffSession`, `AWXRecurringSession`)

**AirwallexPaymentSheet** (`Airwallex/AirwallexPaymentSheet/Sources/`)
- `PaymentSheet` - Entry point for launching payment UI
- `PaymentSheet/` - Tab and accordion payment layouts
- `CollectionViewManager/` - Section-based UI architecture
- Section controllers: `CardPaymentConsentSectionController`, `SchemaPaymentSectionController`, etc.

### Distribution

- **Swift Package Manager**: `Package.swift`
- **CocoaPods**: `Airwallex.podspec`

### Examples App

Located in `Examples/`. Configure API keys in `Examples/Keys/Keys.json`.

## Swift Code Style

Before writing Swift code, read `.swiftlint.yml` and follow its rules.

## Unit Tests

Write new Swift unit tests with Swift Testing. Leave existing XCTest files unchanged unless the task is to migrate them. UI tests and Objective-C tests stay on XCTest.

```swift
import Testing

@Suite
struct SessionTests {
    @Test func initWithDefaultParameters() {
        #expect(session.autoCapture)
    }
}
```

## Git Conventions

### PR Title
Use format: `[TICKET-ID] Short description`

Extract the ticket ID from the branch name. Example: branch `APAM-470-card-element` → title `[APAM-470] Add elementType configuration for embedded payment element`
