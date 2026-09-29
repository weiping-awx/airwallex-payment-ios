//
//  Session.swift
//  Airwallex
//
//  Created by Weiping Li on 2025/8/18.
//  Copyright © 2025 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
import Foundation

/// Unified payment session for one-off and recurring payments.
///
/// This class provides a single interface for working with the simplified consent flow,
/// abstracting away the complexity of different payment scenarios. It handles both
/// standard payment intents and recurring payment configurations through a consistent API.
///
/// - SeeAlso: `AWXSession`, `PaymentConsentOptions`
@objc public final class Session: NSObject, AWXSession {

    /// The payment intent to handle.
    @objc public private(set) var paymentIntent: AWXPaymentIntent?

    /// Provider for delayed payment intent creation.
    /// When set, the payment intent will be created just before confirmation.
    @objc public weak private(set) var paymentIntentProvider: PaymentIntentProvider?

    /// Required for recurring payment
    @objc public let paymentConsentOptions: PaymentConsentOptions?

    /// Only applicable when payment_method.type is card. If true the payment will be captured immediately after authorization succeeds.
    /// Default: YES
    @objc public let autoCapture: Bool

    /// Indicates whether card saving is enabled by default.
    /// Defaults to YES.
    @objc public let autoSaveCardForFuturePayments: Bool

    /// The country code.
    @objc public var countryCode: String

    /// Preferred BCP-47 language identifier for SDK UI.
    @objc public var lang: String?

    /// The billing address.
    @objc public var billing: AWXPlaceDetails?

    /// Specifies the required billing contact fields. Defaults to `.name`.
    @objc public var requiredBillingContactFields: RequiredBillingContactFields

    /// Apple Pay options.
    @objc public var applePayOptions: AWXApplePayOptions?

    /// An array of payment method type names to limit the payment methods displayed on the list screen. Only available ones from your Airwallex account will be applied, any other ones will be ignored. Also the order of payment method list will follow the order of this array. API reference: https://www.airwallex.com/docs/api#/Payment_Acceptance/Config/_api_v1_pa_config_payment_method_types/get JSON Object field: items.name
    @objc public var paymentMethods: [String]?

    /// Return URL for redirecting users back to your app after external payment processing.
    ///
    /// This URL is required when payments are processed outside of your app and users need to be redirected back.
    ///
    /// URL Format Guidelines:
    /// - Use universal links (recommended): https://example.com/
    ///    - Required for wechatpay
    /// - Custom URL schemes (fallback): yourapp://payment/return
    /// - Must be registered in your app's URL schemes or Associated Domains
    ///
    /// Note:
    /// - Universal links are strongly recommended over custom URL schemes for better user experience
    /// - Can be nil if you only support in-app payment methods (Apple Pay, cards)
    ///
    /// - SeeAlso: https://developer.apple.com/documentation/xcode/defining-a-custom-url-scheme-for-your-app
    /// - SeeAlso: https://developer.apple.com/documentation/xcode/supporting-universal-links-in-your-app
    @objc public var returnURL: String?

    /// Whether show stored card.
    @objc public var hidePaymentConsents: Bool

    /// Next trigger by. Used for recurring payments.
    @objc public var nextTriggerByType: AirwallexNextTriggerByType {
        paymentConsentOptions?.nextTriggeredBy ?? .customerType
    }

    /// Merchant trigger reason. Used for recurring payments.
    @objc public var merchantTriggerReason: AirwallexMerchantTriggerReason {
        paymentConsentOptions?.merchantTriggerReason ?? .undefined
    }

    /// Updated payment intent id.
    private var initialPaymentIntentId: String?

    /// Airwallex environment used to resolve the API host.
    /// Defaults to production.
    @objc public var mode: AirwallexSDKMode

    /// Optional API host. When nil, `resolvedBaseURL` uses the host for `mode`.
    @objc public var baseURL: URL?

    /// Checkout token for checkout-session requests.
    /// Nil when this session only authenticates with the payment-intent client secret.
    /// A session may hold both this token and `paymentIntent.clientSecret`; each request chooses which one to send.
    public var checkoutToken: String?

    /// Host for API requests. Uses `baseURL` when set, otherwise the host for `mode`.
    public var resolvedBaseURL: URL {
        if let baseURL {
            return baseURL.appendingPathComponent("")
        }
        return mode.defaultBaseURL
    }

    /// Creates a new unified Session for payment processing.
    ///
    /// This initializer supports both one-off and recurring payment scenarios through a single API.
    /// The session type is automatically determined by the presence of `paymentConsentOptions`:
    /// - **One-off payments**: When `paymentConsentOptions` is nil
    /// - **Recurring payments**: When `paymentConsentOptions` is provided
    ///
    /// - Parameters:
    ///   - paymentIntent: The payment intent containing transaction details (amount, currency, customer).
    ///                   Must have a valid amount and currency.
    ///   - countryCode: The ISO 3166-1 alpha-2 country code (e.g., "US", "AU", "GB").
    ///                 Used for localization and payment method availability.
    ///   - applePayOptions: Configuration for Apple Pay integration. Specify to enable Apple Pay as a payment option.
    ///                     Default: nil (Apple Pay disabled).
    ///   - autoCapture: Whether to automatically capture the payment after successful authorization.
    ///                 - true: Payment is captured immediately (funds are transferred)
    ///                 - false: Payment is only authorized (requires manual capture later)
    ///                 Default: true.
    ///   - autoSaveCardForFuturePayments: Whether to automatically save card details for future payments.
    ///                                   Only applies when customer is logged in. Default: true.
    ///   - billing: Pre-filled billing address information. If provided, billing form fields will be pre-populated.
    ///             Default: nil (user must enter billing information).
    ///   - hidePaymentConsents: Whether to hide previously saved payment methods in the payment sheet.
    ///                         For now, we only display payment consent for cards.
    ///                         - true: Only show new payment method entry
    ///                         - false: Show saved payment methods (if available)
    ///                         Default: false.
    ///   - lang: Preferred BCP-47 language identifier for SDK UI.
    ///   - paymentMethods: Array of payment method identifiers to limit which methods are displayed.
    ///                    Useful for restricting to specific payment types (e.g., ["card", "wechatpay"]).
    ///                    If nil, all available methods for the region are shown. Default: nil.
    ///   - paymentConsentOptions: Configuration for recurring payments including terms of use, billing schedules, and consent parameters.
    ///                           - When provided: Creates a recurring payment session
    ///                           - When nil: Creates a one-off payment session
    ///                           Default: nil.
    ///   - requiredBillingContactFields: Specifies which billing contact fields are mandatory.
    ///                                  Can be combined using OptionSet syntax (e.g., [.name, .address]).
    ///                                  Default: .name.
    ///   - returnURL: The URL to redirect users after payment completion or cancellation when user
    ///               choose a redirect payment, for example: wechatpay.
    ///               Should be a valid URL that your app can handle (e.g., "yourapp://payment/return").
    ///   - mode: Airwallex environment. Defaults to production.
    ///   - baseURL: Optional API host. When nil, the host for `mode` is used.
    @objc public init(paymentIntent: AWXPaymentIntent,
                      countryCode: String,
                      applePayOptions: AWXApplePayOptions? = nil,
                      autoCapture: Bool = true,
                      autoSaveCardForFuturePayments: Bool = true,
                      billing: AWXPlaceDetails? = nil,
                      hidePaymentConsents: Bool = false,
                      lang: String? = nil,
                      paymentMethods: [String]? = nil,
                      paymentConsentOptions: PaymentConsentOptions? = nil,
                      requiredBillingContactFields: RequiredBillingContactFields = .name,
                      returnURL: String? = nil,
                      mode: AirwallexSDKMode = .productionMode,
                      baseURL: URL? = nil) {
        self.paymentIntent = paymentIntent
        self.paymentIntentProvider = nil
        self.paymentConsentOptions = paymentConsentOptions
        self.autoCapture = autoCapture
        self.autoSaveCardForFuturePayments = autoSaveCardForFuturePayments
        self.countryCode = countryCode
        self.lang = lang
        self.billing = billing
        self.requiredBillingContactFields = requiredBillingContactFields
        self.applePayOptions = applePayOptions
        self.paymentMethods = paymentMethods
        self.returnURL = returnURL
        self.hidePaymentConsents = hidePaymentConsents
        self.mode = mode
        self.baseURL = baseURL
        self.checkoutToken = nil
        super.init()
    }

    /// Creates a new unified Session with delayed payment intent creation.
    ///
    /// This initializer allows you to defer the creation of the payment intent until just before
    /// payment confirmation or when it is required.
    ///
    /// - Parameters:
    ///   - paymentIntentProvider: An object conforming to `PaymentIntentProvider` protocol that will create
    ///                           the payment intent when needed. The provider must supply currency,
    ///                           and customerId properties immediately, and create the actual intent asynchronously.
    ///   - countryCode: The ISO 3166-1 alpha-2 country code (e.g., "US", "AU", "GB").
    ///   - applePayOptions: Configuration for Apple Pay integration. Default: nil.
    ///   - autoCapture: Whether to automatically capture the payment after successful authorization. Default: true.
    ///   - autoSaveCardForFuturePayments: Whether to automatically save card details for future payments. Default: true.
    ///   - billing: Pre-filled billing address information. Default: nil.
    ///   - hidePaymentConsents: Whether to hide previously saved payment methods. Default: false.
    ///   - lang: Preferred BCP-47 language identifier for SDK UI.
    ///   - paymentMethods: Array of payment method identifiers to limit display. Default: nil.
    ///   - paymentConsentOptions: Configuration for recurring payments. Default: nil.
    ///   - requiredBillingContactFields: Which billing contact fields are mandatory. Default: .name.
    ///   - returnURL: The URL to redirect users after payment completion for redirect payments.
    ///   - mode: Airwallex environment. Defaults to production.
    ///   - baseURL: Optional API host. When nil, the host for `mode` is used.
    @objc public init(paymentIntentProvider: PaymentIntentProvider,
                      countryCode: String,
                      applePayOptions: AWXApplePayOptions? = nil,
                      autoCapture: Bool = true,
                      autoSaveCardForFuturePayments: Bool = true,
                      billing: AWXPlaceDetails? = nil,
                      hidePaymentConsents: Bool = false,
                      lang: String? = nil,
                      paymentMethods: [String]? = nil,
                      paymentConsentOptions: PaymentConsentOptions? = nil,
                      requiredBillingContactFields: RequiredBillingContactFields = .name,
                      returnURL: String? = nil,
                      mode: AirwallexSDKMode = .productionMode,
                      baseURL: URL? = nil) {
        self.paymentIntent = nil
        self.paymentIntentProvider = paymentIntentProvider
        self.paymentConsentOptions = paymentConsentOptions
        self.autoCapture = autoCapture
        self.autoSaveCardForFuturePayments = autoSaveCardForFuturePayments
        self.countryCode = countryCode
        self.lang = lang
        self.billing = billing
        self.requiredBillingContactFields = requiredBillingContactFields
        self.applePayOptions = applePayOptions
        self.paymentMethods = paymentMethods
        self.returnURL = returnURL
        self.hidePaymentConsents = hidePaymentConsents
        self.mode = mode
        self.baseURL = baseURL
        self.checkoutToken = nil
        super.init()
    }

    /// Creates a checkout session authenticated with `checkoutToken`.
    ///
    /// This session has no payment intent and no payment intent provider.
    /// The other parameters match the payment-intent initializer.
    ///
    /// - Parameters:
    ///   - checkoutToken: Token for checkout-session requests.
    ///   - countryCode: The ISO 3166-1 alpha-2 country code (e.g., "US", "AU", "GB").
    ///   - applePayOptions: Configuration for Apple Pay integration. Default: nil.
    ///   - autoCapture: Whether to automatically capture the payment after successful authorization. Default: true.
    ///   - autoSaveCardForFuturePayments: Whether to automatically save card details for future payments. Default: true.
    ///   - billing: Pre-filled billing address information. Default: nil.
    ///   - hidePaymentConsents: Whether to hide previously saved payment methods. Default: false.
    ///   - lang: Preferred BCP-47 language identifier for SDK UI.
    ///   - paymentMethods: Array of payment method identifiers to limit display. Default: nil.
    ///   - paymentConsentOptions: Configuration for recurring payments. Default: nil.
    ///   - requiredBillingContactFields: Which billing contact fields are mandatory. Default: .name.
    ///   - returnURL: The URL to redirect users after payment completion for redirect payments.
    ///   - mode: Airwallex environment. Defaults to production.
    ///   - baseURL: Optional API host. When nil, the host for `mode` is used.
    public init(checkoutToken: String,
                countryCode: String,
                applePayOptions: AWXApplePayOptions? = nil,
                autoCapture: Bool = true,
                autoSaveCardForFuturePayments: Bool = true,
                billing: AWXPlaceDetails? = nil,
                hidePaymentConsents: Bool = false,
                lang: String? = nil,
                paymentMethods: [String]? = nil,
                paymentConsentOptions: PaymentConsentOptions? = nil,
                requiredBillingContactFields: RequiredBillingContactFields = .name,
                returnURL: String? = nil,
                mode: AirwallexSDKMode = .productionMode,
                baseURL: URL? = nil) {
        self.paymentIntent = nil
        self.paymentIntentProvider = nil
        self.paymentConsentOptions = paymentConsentOptions
        self.autoCapture = autoCapture
        self.autoSaveCardForFuturePayments = autoSaveCardForFuturePayments
        self.countryCode = countryCode
        self.lang = lang
        self.billing = billing
        self.requiredBillingContactFields = requiredBillingContactFields
        self.applePayOptions = applePayOptions
        self.paymentMethods = paymentMethods
        self.returnURL = returnURL
        self.hidePaymentConsents = hidePaymentConsents
        self.mode = mode
        self.baseURL = baseURL
        self.checkoutToken = checkoutToken
        super.init()
    }

    /// The customer ID associated with the current payment intent, or `nil` if not available.
    @objc public var customerId: String? {
        paymentIntent?.customerId ?? paymentIntentProvider?.customerId
    }

    /// The three-letter currency code for the current payment.
    @objc public var currency: String {
        paymentIntent?.currency ?? paymentIntentProvider?.currency ?? paymentConsentOptions?.termsOfUse?.paymentCurrency ?? ""
    }

    /// The payment amount.
    @objc public var amount: NSDecimalNumber {
        if let intentAmount = paymentIntent?.amount {
            return intentAmount
        }
        if let providerAmount = paymentIntentProvider?.amount {
            return providerAmount
        }
        return .zero
    }

    /// The payment intent ID, or `nil` if not available.
    @objc public var paymentIntentId: String? {
        paymentIntent?.id ?? initialPaymentIntentId
    }

    /// The transaction mode, based on the presence of recurring options.
    /// `"recurring"` for recurring payments, `"oneoff"` for one-time payments.
    @objc public var transactionMode: String {
        paymentConsentOptions == nil ? AWXPaymentTransactionModeOneOff : AWXPaymentTransactionModeRecurring
    }

    @objc public func updateInitialPaymentIntentId(_ initialPaymentIntentId: String) {
        self.initialPaymentIntentId = initialPaymentIntentId
    }

    /// Ensures that a payment intent exists, creating it from the provider if necessary.
    ///
    /// This method checks if a payment intent already exists. If not, it uses the
    /// `paymentIntentProvider` to create one asynchronously. The created intent is
    /// cached for subsequent calls.
    ///
    /// - Returns: The payment intent (either existing or newly created)
    /// - Throws: An error if:
    ///   - Both `paymentIntent` and `paymentIntentProvider` are nil
    ///   - The provider's `createPaymentIntent()` method throws an error
    @discardableResult
    package func ensurePaymentIntent() async throws -> AWXPaymentIntent {
        // Return existing intent if available
        if let paymentIntent {
            ClientSecret.update(paymentIntent.clientSecret)
            return paymentIntent
        }

        // Ensure provider exists
        guard let provider = paymentIntentProvider else {
            throw NSError(
                domain: AWXSDKErrorDomain,
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Payment intent not available. Either provide a payment intent or a provider."]
            )
        }

        // Create intent from provider
        var intent: AWXPaymentIntent
        do {
            intent = try await provider.createPaymentIntent()
        } catch {
            if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil {
                AnalyticsLogger.shared().logError(
                    withName: "ensure_intent",
                    additionalInfo: ["message": error.localizedDescription]
                )
            }
            throw error
        }

        assert(intent.customerId == provider.customerId)
        assert(intent.currency == provider.currency)
        assert(intent.amount == provider.amount)

        if let currency = paymentConsentOptions?.termsOfUse?.paymentCurrency {
            assert(currency == intent.currency)
        }

        // Cache the created intent
        paymentIntent = intent
        ClientSecret.update(intent.clientSecret)

        return intent
    }
}
