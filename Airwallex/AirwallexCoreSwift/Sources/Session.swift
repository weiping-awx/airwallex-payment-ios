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
/// - SeeAlso: `PaymentConsentOptions`
public final class Session {

    /// The payment intent to handle.
    public package(set) var paymentIntent: AWXPaymentIntent?

    /// Provider for delayed payment intent creation.
    /// When set, the payment intent will be created just before confirmation.
    public weak private(set) var paymentIntentProvider: PaymentIntentProvider?

    /// Required for recurring payment
    public let paymentConsentOptions: PaymentConsentOptions?

    /// Only applicable when payment_method.type is card. If true the payment will be captured immediately after authorization succeeds.
    /// Default: YES
    public let autoCapture: Bool

    /// The country code.
    public let countryCode: String

    /// Preferred BCP-47 language identifier for SDK UI.
    public let lang: String?

    /// The billing address.
    public let billing: AWXPlaceDetails?

    /// Apple Pay options.
    public let applePayOptions: AWXApplePayOptions?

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
    public let returnURL: String?

    /// Checkout token for checkout-session requests.
    /// Nil for a session created with a payment intent or a payment intent provider.
    public let checkoutToken: String?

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
    public init(paymentIntent: AWXPaymentIntent,
                countryCode: String,
                applePayOptions: AWXApplePayOptions? = nil,
                autoCapture: Bool = true,
                billing: AWXPlaceDetails? = nil,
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
    ///   - billing: Pre-filled billing address information. Default: nil.
    ///   - lang: Preferred BCP-47 language identifier for SDK UI.
    ///   - paymentConsentOptions: Configuration for recurring payments. Default: nil.
    ///   - returnURL: The URL to redirect users after payment completion for redirect payments.
    public init(paymentIntentProvider: PaymentIntentProvider,
                countryCode: String,
                applePayOptions: AWXApplePayOptions? = nil,
                autoCapture: Bool = true,
                billing: AWXPlaceDetails? = nil,
                lang: String? = nil,
                paymentConsentOptions: PaymentConsentOptions? = nil,
                returnURL: String? = nil) {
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
    ///   - billing: Pre-filled billing address information. Default: nil.
    ///   - lang: Preferred BCP-47 language identifier for SDK UI.
    ///   - paymentConsentOptions: Configuration for recurring payments. Default: nil.
    ///   - returnURL: The URL to redirect users after payment completion for redirect payments.
    public init(checkoutToken: String,
                countryCode: String,
                applePayOptions: AWXApplePayOptions? = nil,
                autoCapture: Bool = true,
                billing: AWXPlaceDetails? = nil,
                lang: String? = nil,
                paymentConsentOptions: PaymentConsentOptions? = nil,
                returnURL: String? = nil) {
        self.paymentIntent = nil
        self.paymentIntentProvider = nil
        self.paymentConsentOptions = paymentConsentOptions
        self.autoCapture = autoCapture
        self.countryCode = countryCode
        self.lang = lang
        self.billing = billing
        self.applePayOptions = applePayOptions
        self.returnURL = returnURL
        self.checkoutToken = checkoutToken
    }
}

public extension Session {

    /// The customer ID associated with the current payment intent, or `nil` if not available.
    var customerId: String? {
        paymentIntent?.customerId ?? paymentIntentProvider?.customerId
    }

    /// The three-letter currency code for the current payment.
    var currency: String {
        paymentIntent?.currency ?? paymentIntentProvider?.currency ?? paymentConsentOptions?.termsOfUse?.paymentCurrency ?? ""
    }

    /// The payment amount.
    var amount: NSDecimalNumber {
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
        paymentIntent?.id
    }

    /// The transaction mode, based on the presence of recurring options.
    /// `"recurring"` for recurring payments, `"oneoff"` for one-time payments.
    var transactionMode: String {
        paymentConsentOptions == nil ? AWXPaymentTransactionModeOneOff : AWXPaymentTransactionModeRecurring
    }

    /// Next trigger by. Used for recurring payments.
    var nextTriggerByType: AirwallexNextTriggerByType {
        paymentConsentOptions?.nextTriggeredBy ?? .customerType
    }

    /// Merchant trigger reason. Used for recurring payments.
    var merchantTriggerReason: AirwallexMerchantTriggerReason {
        paymentConsentOptions?.merchantTriggerReason ?? .undefined
    }
}
