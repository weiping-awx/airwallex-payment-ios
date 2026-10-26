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

    /// Required for recurring payment.
    public private(set) var paymentConsentOptions: PaymentConsentOptions?

    /// Only applicable when payment_method.type is card. If true the payment will be captured immediately after authorization succeeds.
    /// Default: YES
    public private(set) var autoCapture: Bool

    /// The country code.
    public private(set) var countryCode: String

    /// Preferred BCP-47 language identifier for SDK UI.
    public private(set) var lang: String?

    /// The billing address.
    public private(set) var billing: AWXPlaceDetails?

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
    public private(set) var returnURL: String?

    /// Checkout token for checkout-session requests.
    /// Nil for a session created with a payment intent or a payment intent provider.
    public let checkoutToken: String?

    /// Payer payload for a session created from `POST /checkout_sessions/request`.
    /// Nil until `apply(_:)` stores the response.
    package var checkoutSession: RequestCheckoutResponse?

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
                countryCode: String = currentCountryCode,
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
        self.checkoutSession = nil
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
                countryCode: String = currentCountryCode,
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
        self.checkoutSession = nil
    }

    /// Creates a checkout session before the payer response is loaded.
    ///
    /// `apply(_:)` fills consent options, capture, and country from the response.
    /// Language, billing, and return URL are filled only when they are still nil.
    public init(
        checkoutToken: String,
        countryCode: String = currentCountryCode,
        applePayOptions: AWXApplePayOptions? = nil,
        billing: AWXPlaceDetails? = nil,
        lang: String? = nil,
        returnURL: String? = nil
    ) {
        self.paymentIntent = nil
        self.paymentIntentProvider = nil
        self.paymentConsentOptions = nil
        self.autoCapture = true
        self.countryCode = countryCode
        self.lang = lang
        self.billing = billing
        self.applePayOptions = applePayOptions
        self.returnURL = returnURL
        self.checkoutToken = checkoutToken
        self.checkoutSession = nil
    }

    /// Stores the payer `checkout_sessions/request` response on this session.
    package func apply(_ response: RequestCheckoutResponse) {
        checkoutSession = response
        paymentConsentOptions = Self.consentOptions(from: response)
        autoCapture = response.configuration.paymentMethodOptions?.autoCapture ?? true
        if let shopperCountryCode = response.shopperCountryCode, !shopperCountryCode.isEmpty {
            countryCode = shopperCountryCode
        }
        if lang == nil {
            lang = response.preferredLocale
        }
        if billing == nil {
            billing = Self.billing(from: response.customer)
        }
        if returnURL == nil {
            returnURL = response.returnURL?.absoluteString
        }
    }

    /// ISO country code of the current locale. Empty when the locale has no region.
    public static var currentCountryCode: String {
        (Locale.current as NSLocale).countryCode ?? ""
    }

    private static func consentOptions(from response: RequestCheckoutResponse) -> PaymentConsentOptions? {
        switch response.mode {
        case .subscription, .setup:
            let nextTriggeredBy = response.configuration.paymentOptions?.paymentMethodSave?.nextTriggeredBy ?? .customer
            return PaymentConsentOptions(nextTriggeredBy: nextTriggeredBy)
        case .payment:
            return nil
        }
    }

    private static func billing(from customer: RequestCheckoutResponse.Customer?) -> AWXPlaceDetails? {
        guard let customer else { return nil }
        let nameParts = customer.name?
            .split(whereSeparator: \.isWhitespace)
            .map(String.init) ?? []
        let firstName = nameParts.first ?? ""
        let lastName = nameParts.dropFirst().joined(separator: " ")
        let address = address(from: customer.address)
        let hasContact = !firstName.isEmpty
            || !lastName.isEmpty
            || !(customer.email ?? "").isEmpty
            || !(customer.phoneNumber ?? "").isEmpty
            || address != nil
        guard hasContact else { return nil }
        let billing = AWXPlaceDetails()
        billing.firstName = firstName
        billing.lastName = lastName
        billing.email = customer.email
        billing.phoneNumber = customer.phoneNumber
        billing.address = address
        return billing
    }

    private static func address(from address: RequestCheckoutResponse.Address?) -> AWXAddress? {
        guard let address else { return nil }
        let fields = [address.countryCode, address.state, address.city, address.street, address.postcode]
        guard fields.contains(where: { ($0 ?? "").isEmpty == false }) else { return nil }
        let value = AWXAddress()
        value.countryCode = address.countryCode
        value.state = address.state
        value.city = address.city
        value.street = address.street
        value.postcode = address.postcode
        return value
    }
}

public extension Session {

    enum ValidationError: LocalizedError, CustomNSError {
        case invalidPaymentIntent(String)
        case invalidCheckoutSession(String)
        case invalidCustomerId(String)
        case invalidData(String)
        case invalidAmount(String)

        public static var errorDomain: String {
            AWXSDKErrorDomain
        }

        public var errorUserInfo: [String: Any] {
            [NSLocalizedDescriptionKey: errorDescription]
        }

        var errorDescription: String {
            switch self {
            case .invalidPaymentIntent(let message):
                return message
            case .invalidCheckoutSession(let message):
                return message
            case .invalidCustomerId(let message):
                return message
            case .invalidData(let message):
                return message
            case .invalidAmount(let message):
                return message
            }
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
            return intentAmount.decimalValue
        }
        if let providerAmount = paymentIntentProvider?.amount {
            return providerAmount.decimalValue
        }
        return .zero
    }

    /// The payment intent ID, or `nil` if not available.
    var paymentIntentId: String? {
        paymentIntent?.id
    }

    /// The PA client secret for this session.
    var clientSecret: String? {
        if isCheckoutSession {
            return checkoutSession?.clientSecret
        }
        return paymentIntent?.clientSecret
    }

    /// The transaction mode, based on the presence of recurring options.
    /// `"recurring"` for recurring payments, `"oneoff"` for one-time payments.
    var transactionMode: String {
        paymentConsentOptions == nil ? TransactionMode.oneOff : TransactionMode.recurring
    }

    /// Next trigger by. Used for recurring payments.
    var nextTriggerByType: NextTriggerBy {
        paymentConsentOptions?.nextTriggeredBy ?? .customer
    }

    /// Merchant trigger reason. Used for recurring payments.
    var merchantTriggerReason: MerchantTriggerReason {
        paymentConsentOptions?.merchantTriggerReason ?? .undefined
    }
}
