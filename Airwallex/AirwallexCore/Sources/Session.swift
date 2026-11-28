//
//  Session.swift
//  Airwallex
//
//  Created by Weiping Li on 2025/8/18.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import Foundation

/// Unified payment session for one-off and recurring payments.
///
/// This class provides a single interface for working with the simplified consent flow,
/// abstracting away the complexity of different payment scenarios. It handles both
/// standard payment intents and recurring payment configurations through a consistent API.
///
/// - SeeAlso: `PaymentConsentOptions`
public final class Session {

    /// The payment intent to handle.
    public package(set) var paymentIntent: PaymentIntent?

    /// Provider for delayed payment intent creation.
    /// When set, the payment intent will be created just before confirmation.
    public private(set) var paymentIntentProvider: PaymentIntentProvider?

    /// Required for recurring payment.
    public private(set) var paymentConsentOptions: PaymentConsentOptions?

    /// Only applicable when payment_method.type is card. If true the payment will be captured immediately after authorization succeeds.
    /// Default: YES
    public private(set) var autoCapture: Bool

    /// The country code.
    public private(set) var countryCode: String

    /// Preferred BCP-47 language identifier for SDK UI.
    public private(set) var lang: String?

    /// Prefilled billing information.
    public private(set) var billing: ContactInfo?

    /// Apple Pay options.
    public let applePayOptions: ApplePayOptions?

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
    public private(set) var returnURL: String?

    /// Checkout token for checkout-session requests.
    /// Nil for a session created with a payment intent or a payment intent provider.
    public let checkoutToken: String?

    /// Payer payload for a session created from `POST /checkout_sessions/request`.
    /// Nil until `apply(_:)` stores the response.
    private(set) var checkoutSession: CheckoutSessionResponse?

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
    ///   - billing: Pre-filled billing address information. If provided, billing form fields will be pre-populated.
    ///             Default: nil (user must enter billing information).
    ///   - lang: Preferred BCP-47 language identifier for SDK UI.
    ///   - paymentConsentOptions: Configuration for recurring payments including terms of use, billing schedules, and consent parameters.
    ///                           - When provided: Creates a recurring payment session
    ///                           - When nil: Creates a one-off payment session
    ///                           Default: nil.
    ///   - returnURL: The URL to redirect users after payment completion or cancellation when user
    ///               choose a redirect payment, for example: wechatpay.
    ///               Should be a valid URL that your app can handle (e.g., "yourapp://payment/return").
    public init(paymentIntent: PaymentIntent,
                countryCode: String = currentCountryCode,
                applePayOptions: ApplePayOptions? = nil,
                autoCapture: Bool = true,
                billing: ContactInfo? = nil,
                lang: String? = nil,
                paymentConsentOptions: PaymentConsentOptions? = nil,
                returnURL: String? = nil) {
        self.paymentIntent = paymentIntent
        self.paymentIntentProvider = nil
        self.paymentConsentOptions = paymentConsentOptions
        self.autoCapture = autoCapture
        self.countryCode = countryCode
        self.lang = lang
        self.billing = billing
        self.applePayOptions = applePayOptions
        self.returnURL = returnURL
        self.checkoutToken = nil
        self.checkoutSession = nil
    }

    /// Creates a new unified Session with delayed payment intent creation.
    ///
    /// This initializer allows you to defer the creation of the payment intent until just before
    /// payment confirmation or when it is required.
    ///
    /// - Parameters:
    ///   - paymentIntentProvider: A `PaymentIntentProvider` that supplies `amount`, `currency`, and `customerId`,
    ///                           and creates the payment intent asynchronously when needed.
    ///   - countryCode: The ISO 3166-1 alpha-2 country code (e.g., "US", "AU", "GB").
    ///   - applePayOptions: Configuration for Apple Pay integration. Default: nil.
    ///   - autoCapture: Whether to automatically capture the payment after successful authorization. Default: true.
    ///   - billing: Pre-filled billing address information. Default: nil.
    ///   - lang: Preferred BCP-47 language identifier for SDK UI.
    ///   - paymentConsentOptions: Configuration for recurring payments. Default: nil.
    ///   - returnURL: The URL to redirect users after payment completion for redirect payments.
    public init(
        paymentIntentProvider: PaymentIntentProvider,
        countryCode: String = currentCountryCode,
        applePayOptions: ApplePayOptions? = nil,
        autoCapture: Bool = true,
        billing: ContactInfo? = nil,
        lang: String? = nil,
        paymentConsentOptions: PaymentConsentOptions? = nil,
        returnURL: String? = nil
    ) {
        self.paymentIntent = nil
        self.paymentIntentProvider = paymentIntentProvider
        self.paymentConsentOptions = paymentConsentOptions
        self.autoCapture = autoCapture
        self.countryCode = countryCode
        self.lang = lang
        self.billing = billing
        self.applePayOptions = applePayOptions
        self.returnURL = returnURL
        self.checkoutToken = nil
        self.checkoutSession = nil
    }

    /// Creates a checkout session before the payer response is loaded.
    ///
    /// `apply(_:)` fills consent options, capture, and country from the response.
    /// Language, billing, and return URL are filled only when they are still nil.
    package init(
        checkoutToken: String,
        applePayOptions: ApplePayOptions? = nil
    ) {
        self.checkoutToken = checkoutToken
        self.applePayOptions = applePayOptions
        self.autoCapture = true
        self.countryCode = Self.currentCountryCode
    }

    /// Payment result from `checkout_sessions/confirm`. The loaded checkout session stays in place.
    package private(set) var confirmedCheckout: ConfirmCheckoutResponse?

    /// Stores the payer `checkout_sessions/request` response on this session.
    package func apply(_ response: CheckoutSessionResponse) {
        checkoutSession = response
        confirmedCheckout = nil
        paymentConsentOptions = response.paymentConsentOptions
        autoCapture = response.configuration.paymentMethodOptions?.autoCapture ?? true
        if let shopperCountryCode = response.shopperCountryCode {
            countryCode = shopperCountryCode
        }
        lang = response.preferredLocale
        billing = response.customer?.populated
        returnURL = response.returnURL?.absoluteString
    }

    /// Records a `checkout_sessions/confirm` result without replacing the loaded checkout session.
    package func apply(_ response: ConfirmCheckoutResponse) {
        confirmedCheckout = response
    }

    /// ISO country code of the current locale. Empty when the locale has no region.
    public static var currentCountryCode: String {
        (Locale.current as NSLocale).countryCode ?? ""
    }
}

public extension Session {
    /// Validates that the session has coherent country, currency, amount, customer, and credential settings.
    package func validate() throws(AirwallexError) {
        guard NSLocale.isoCountryCodes.contains(countryCode) else {
            throw AirwallexError(
                code: .invalidSession,
                message: "invalid country code: \(String(describing: countryCode))"
            )
        }

        guard NSLocale.isoCurrencyCodes.contains(currency) else {
            throw AirwallexError(
                code: .invalidSession,
                message: "Invalid currency code: \(String(describing: currency)), ISO 4217 currency code required"
            )
        }

        guard paymentIntent != nil || paymentIntentProvider != nil || isCheckoutSession else {
            throw AirwallexError(
                code: .invalidPaymentIntent,
                message: "Payment intent, intent provider, or checkout token should exist"
            )
        }
        if let paymentIntent {
            try validate(paymentIntent: paymentIntent)
            if let options = paymentConsentOptions {
                guard let customerId = customerId, !customerId.isEmpty else {
                    throw AirwallexError(
                        code: .invalidCustomerId,
                        message: "Customer ID required"
                    )
                }
                try options.validate()
                if let currency = options.termsOfUse?.paymentCurrency {
                    guard paymentIntent.currency == currency else {
                        throw AirwallexError(
                            code: .invalidSession,
                            message: "There is a currency mismatch between the payment intent and the terms of use"
                        )
                    }
                }
            } else {
                guard let amount = paymentIntent.amount, amount > 0 else {
                    throw AirwallexError(
                        code: .invalidAmount,
                        message: "Amount should greater than 0 for one-off payment"
                    )
                }
            }
        }
        if let customerId = customerId {
            guard !customerId.isEmpty else {
                throw AirwallexError(
                    code: .invalidCustomerId,
                    message: "Customer ID should never be empty string"
                )
            }
        }
    }

    private func validate(paymentIntent: PaymentIntent) throws(AirwallexError) {
        guard !paymentIntent.id.isEmpty else {
            throw AirwallexError(
                code: .invalidPaymentIntent,
                message: "Intent id required"
            )
        }

        guard let clientSecret = paymentIntent.clientSecret, !clientSecret.isEmpty else {
            throw AirwallexError(
                code: .invalidPaymentIntent,
                message: "Client secret required"
            )
        }
    }

    /// A session created with a non-empty checkout token.
    var isCheckoutSession: Bool {
        guard let checkoutToken else { return false }
        return !checkoutToken.isEmpty
    }

    /// The customer ID associated with the current payment intent, or `nil` if not available.
    var customerId: String? {
        if isCheckoutSession {
            return checkoutSession?.customerIdentifier
        }
        return paymentIntent?.customerId ?? paymentIntentProvider?.customerId
    }

    /// The three-letter currency code for the current payment.
    var currency: String {
        if isCheckoutSession {
            return checkoutSession?.currency ?? ""
        }
        return paymentIntent?.currency ?? paymentIntentProvider?.currency ?? paymentConsentOptions?.termsOfUse?.paymentCurrency ?? ""
    }

    /// The payment amount.
    var amount: Decimal {
        if isCheckoutSession {
            return checkoutSession?.amount ?? .zero
        }
        if let intentAmount = paymentIntent?.amount {
            return intentAmount
        }
        if let providerAmount = paymentIntentProvider?.amount {
            return providerAmount
        }
        return .zero
    }

    /// The payment intent ID, or `nil` if not available.
    var paymentIntentId: String? {
        if isCheckoutSession {
            return confirmedCheckout?.paymentIntent?.id ?? checkoutSession?.paymentIntent?.id
        }
        return paymentIntent?.id
    }

    /// The PA client secret for this session.
    var clientSecret: String? {
        if isCheckoutSession {
            return checkoutSession?.clientSecret
        }
        return paymentIntent?.clientSecret
    }

    /// Whether this session uses deferred payment intent creation via a `PaymentIntentProvider`.
    var isExpressCheckout: Bool {
        paymentIntentProvider != nil
    }

    /// The transaction mode, based on the presence of recurring options.
    /// `.recurring` for recurring payments, `.oneOff` for one-time payments.
    var transactionMode: TransactionMode {
        paymentConsentOptions == nil ? .oneOff : .recurring
    }

    /// Merchant trigger reason. Used for recurring payments.
    var merchantTriggerReason: MerchantTriggerReason? {
        paymentConsentOptions?.merchantTriggerReason
    }

    /// Card-saving policy derived from the session configuration and checkout response.
    package enum CardSavePolicy: Equatable, Sendable {
        /// Card saving is not offered or enabled.
        case disabled
        /// Show a save-card opt-in; save only when the shopper chooses to.
        case collectConsent(nextTriggeredBy: NextTriggerBy)
        /// Card is saved automatically without a checkbox.
        case automatic(nextTriggeredBy: NextTriggerBy)
    }

    /// Card-saving policy for this session.
    package var cardSavePolicy: CardSavePolicy {
        guard let customerId, !customerId.isEmpty else {
            return .disabled
        }
        if isCheckoutSession {
            guard let checkoutSession else {
                return .disabled
            }
            switch checkoutSession.mode {
            case .setup:
                return .automatic(nextTriggeredBy: checkoutSession.nextTriggeredBy ?? .merchant)
            case .payment:
                let trigger = checkoutSession.nextTriggeredBy ?? .customer
                switch checkoutSession.configuration.paymentOptions?.paymentMethodSave?.mode ?? .collectConsent {
                case .enabled:
                    return .automatic(nextTriggeredBy: trigger)
                case .collectConsent:
                    return .collectConsent(nextTriggeredBy: trigger)
                case .disabled, .unknown:
                    return .disabled
                }
            case .subscription, .unknown:
                return .disabled
            }
        }
        if let paymentConsentOptions {
            return .automatic(nextTriggeredBy: paymentConsentOptions.nextTriggeredBy)
        }
        return .collectConsent(nextTriggeredBy: .customer)
    }

    /// Card schemes allowed by the checkout session, or `nil` for non-checkout sessions.
    package var supportedCardSchemes: [CardBrand]? {
        guard isCheckoutSession else { return nil }
        return checkoutSession?.supportedCardSchemes ?? []
    }
}
