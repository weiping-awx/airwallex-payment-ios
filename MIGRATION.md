# Migration Guides
## Migrating from 6.x to 7.x

This is a **source-breaking** change. Public payment APIs now take a concrete `Session` only.

### Session

- Call `PaymentContext.configure(mode:baseURL:)` once. Pass a `Session` or `checkoutToken` directly into `PaymentSheet` or `PaymentElement` (call `sheet.launch(from: self, style: ...)`). For low-level API payments, construct a `PaymentContext(session:hostViewController:)` or `PaymentContext(checkoutToken:applePayOptions:hostViewController:)` and call `context.start*`.
- Removed: `Session.mode`, `Session.baseURL`, and `Session.resolvedBaseURL`. `mode` and `baseURL` are static on `PaymentContext` and are set by `configure`.
- Removed: the public `PaymentSessionHandler`. Use `PaymentContext.startApplePay()`, `startCardPayment`, `startConsentPayment`, and `startRedirectPayment`.
- Removed: the public `APIClient` type. Send payment API requests through `context.apiClient`.
- Removed: `AWXSession`. Use `Session`.
- Removed: `AWXOneOffSession`, `AWXRecurringSession`, `AWXRecurringWithIntentSession`.
- Recurring payments use `PaymentConsentOptions` on `Session` (amount `0` creates a consent only; amount `> 0` confirms the intent as well).

```swift
try PaymentContext.configure(mode: .demo, baseURL: nil)
PaymentContext.isAnalyticsEnabled = true
PaymentContext.isLocalLogFileEnabled = false

// UI integration
let sheet = try PaymentSheet(session: session, configuration: configuration) { paymentMethod, result in }
try sheet.launch(from: self)
let element = try await PaymentElement(session: session, configuration: configuration, delegate: self)

// Checkout session UI integration
let checkoutSheet = try PaymentSheet(checkoutToken: checkoutToken, configuration: checkoutConfiguration) { paymentMethod, result in }
try checkoutSheet.launch(from: self)

// Low-level API integration
let context = PaymentContext(session: session, hostViewController: self)
let result = await context.startCardPayment(with: card)
let methods = try await context.apiClient.getPaymentMethodTypes(request)
```

### Logging

- Removed: the public `NSObject` `log:` / `logMesage:` category. SDK modules use `SDKLogger`.
- Removed: `Airwallex` analytics and local-log methods. Set `PaymentContext.isAnalyticsEnabled` and `PaymentContext.isLocalLogFileEnabled`.

### Providers

Removed: `AWXCardProvider` and `AWXApplePayProvider`. Call `PaymentContext.start*` (the Swift providers stay internal to the SDK).

### Error Handling & Typed Throws

- Minimum Swift tools version is now **6.0** (using Swift 5 language mode).
- Replaced `PaymentContext.ConfigurationError`, `Session.ValidationError`, `PaymentSheet.LaunchError`, `AWXSDKErrorCode`, `AWXSDKErrorDomain`, `ErrorLoggable`, and raw `NSError`s with a unified `AirwallexError` struct (`code: AirwallexError.Code`, `message: String`, `apiDetails: AirwallexError.APIDetails?`, `underlyingError: (any Error)?`, `AirwallexError.errorDomain`).
- Public SDK throwing APIs (`PaymentContext.configure`, `PaymentSheet.init`, `PaymentSheet.launch`, `PaymentElement.init`, and `APIClientProtocol` methods) now use Swift typed throws: `throws(AirwallexError)`. `Session.validate()` is now internal to the SDK.
- `PaymentResult.failure` now carries a typed `AirwallexError` (`case failure(AirwallexError)` and `public var error: AirwallexError?`).

```swift
do {
    try PaymentContext.configure(mode: .staging)
    let sheet = try PaymentSheet(session: session, configuration: configuration) { paymentMethod, result in
        if case .failure(let error) = result {
            print(error.code.rawValue, error.message, error.apiDetails?.code as Any)
        }
    }
    try sheet.launch(from: self)
} catch {
    // `error` is typed as `AirwallexError`
    print(error.code, error.localizedDescription)
}
```

### Card Brands & Validation

- Replaced Objective-C `AWXCardBrand` and `AWXBrandType` with the open Swift `CardBrand` enum (`PaymentMethodTypeConfig.cardSchemes`, `CheckoutSessionResponse.supportedCardSchemes`, and `PaymentSheet.Configuration.supportedCardBrands`).
- Removed Objective-C `AWXCardValidator` and `AWXBrand` from the public headers.

## Migrating from versions < 6.0.0

### Dependency optimization
- Separation of Integrations:
  - UI Integration and Low-level Integration are now separated. You can add minimum dependency for Low-level Integration by adding `AirwallexPayment` only.
- WeChat Pay Support:
  - WeChat Pay is not supported by default because it requires embedding a third-party framework (`WeChatOpenSDK`). To enable WeChat Pay, you must explicitly add dependency for `AirwallexWeChatPay`.
- Consistent Naming:
  - Module/Subspec names are now consistent across both Swift Package Manager (SPM) and CocoaPods.

#### Dependency Graph - New:
```
Airwallex
└── AirwallexPaymentSheet
    └── AirwallexPayment
        └── AirwallexCore
            ├── AirwallexRisk (binary target)
            └── AirTracker (binary target)

AirwallexWeChatPay
│── AirwallexCore
│    ├── AirwallexRisk (binary target)
│    └── AirTracker (binary target)
└── WechatOpenSDKDynamic (binary target)
```
#### Dependency Graph - Old:
- Swift Package manager:
```
Airwallex
├── AirwallexCore
│   ├── AirwallexRisk (binary target)
│   └── AirTracker (binary target)
├── AirwallexApplePay
│   └── AirwallexCore
├── AirwallexCard
│   └── AirwallexCore
├── AirwallexRedirect
│   └── AirwallexCore
└── AirwallexWeChatPay
    ├── AirwallexCore
    │   ├── AirwallexRisk (binary target)
    │   └── AirTracker (binary target)
    └── WechatOpenSDKDynamic (binary target)
```
- CocoaPods:
```
Airwallex
├── Core
│   ├── AirTracker.xcframework (vendored framework)
│   └── AirwallexRisk.xcframework (vendored framework)
├── WeChatPay
│   ├── Core
│   └── WechatOpenSDKDynamic.xcframework (vendored framework)
├── Card
│   └── Core
├── Redirect
│   └── Core
└── ApplePay
    └── Core
```
For more details please refer to [README - Integration](README.md#integration)
### UI Integration
Use the API in `AWXUIContext` to launch Airwallex Payment Sheet

#### New:
``` swift
//  Launch Payment Sheet
AWXUIContext.launchPayment(
    from: "hosting view controller which also handles AWXPaymentResultDelegate",
    session: "The session created above",
    filterBy: "An optional array of payment method names used to filter the payment methods returned by the server",
    launchStyle: "present or push",
    layout: "tab/accordion"
)
// Launch Card Payment Directly
AWXUIContext.launchCardPayment(
    from: "hosting view controller which also handles AWXPaymentResultDelegate",
    session: "The session created above",
    supportedBrands: "accepted card brands, should not be empty",
    launchStyle: "present or push"
)
```
>[!TIP]
> Now you don't need to explicitly set `session` and `delegate` on `AWXUIContext` before you call `AWXUIContext.launchPayment(...)`. 

#### Old:
``` objc
AWXUIContext *context = [AWXUIContext sharedContext];
context.delegate = "The target to handle AWXPaymentResultDelegate protocol";
context.session = "The session created above";
//  Launch Payment Sheet
[context presentEntirePaymentFlowFrom:self];
// Launch Card Payment Directly
[context presentCardPaymentFlowFrom:self cardSchemes:["available card schemes"]];
```

### Low-level API Integration
Replace providers with `PaymentContext.start*`.

You no longer need to interact with providers like `AWXCardProvider` or `AWXApplePayProvider`, which introduced unnecessary complexity and required you to handle `AWXProviderDelegate`, which is mainly for internal usage.

#### New:
```swift
try PaymentContext.configure(mode: .demo)
let context = PaymentContext(session: session, hostViewController: self)

let result = await context.startCardPayment(with: card)
let result = await context.startConsentPayment(with: consent)
let result = await context.startConsentPayment(withId: consentId)
let result = await context.startApplePay()
let result = await context.startRedirectPayment(with: name, additionalInfo: info)
```

#### Old:
```objc
AWXCardProvider *provider = [[AWXCardProvider alloc] initWithDelegate:"The target to handle AWXProviderDelegate protocol" session:"The session created above"];
// After initialization, you will need to store the provider in your view controller or class that is tied to your view's lifecycle
self.provider = provider;

// Confirm intent with card and billing
[provider confirmPaymentIntentWithCard:"The AWXCard object collected by your custom UI" billing:"The AWXPlaceDetails object collected by your custom UI" saveCard:"Whether you want the card to be saved as payment consent for future payments"];

// Confirm intent with a payment consent object (AWXPaymentConsent)
[provider confirmPaymentIntentWithPaymentConsent:paymentConsent];

// Confirm intent with a valid payment consent ID only when the saved card is **network token**
[provider confirmPaymentIntentWithPaymentConsentId:@"cst_xxxxxxxxxx"];
```

