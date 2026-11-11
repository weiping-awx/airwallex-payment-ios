//
//  CheckoutSessionResponse.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation
#if canImport(AirwallexCore)
import AirwallexCore
#endif

/// Payload from `POST /api/v1/payer/checkout_sessions/request`.
///
/// Wire keys are camelCase. Unknown keys are ignored.
public struct CheckoutSessionResponse: Decodable, Equatable {
    /// Seller id. Required.
    public let sellerId: String
    /// Hosted UI mode. Required.
    public let uiMode: String
    /// `SUBSCRIPTION`, `PAYMENT`, or `SETUP`. Required.
    public let mode: Mode
    /// `PAYMENT` or `BILLING`. Required.
    public let type: CheckoutType
    /// `OPEN`, `REQUESTED`, `PENDING`, `COMPLETED`, `CANCELLED`, or `EXPIRED`. Required.
    public let status: Status
    /// ISO-8601 instant. Required.
    public let expiresAt: String
    /// Checkout locale. Optional.
    public let locale: String?
    /// Current shopper payable amount. May include surcharge or a currency-switcher quote. Optional.
    public let amount: Decimal?
    /// Current shopper payment currency. Optional.
    public let currency: String?
    /// Shopper country from checkout UI.
    public let ipCountryCode: String?
    /// PA client secret used by checkout.
    public let clientSecret: String?
    /// PA customer id. Optional.
    public let customerId: String?
    /// Unique identifier of the Payment Consent related to this Payment Intent.
    public let paymentConsentId: String?
    /// Hosted checkout options. Optional.
    public let uiOptions: UIOptions?
    /// Payment-method availability, country restrictions, and payment options. Required.
    public let configuration: Configuration
    /// Backend-resolved collection requirements. Required. Inner booleans are always present.
    public let dataCollection: DataCollection
    /// Prefilled and resolved customer information. Optional.
    public let customer: ContactInfo?
    /// Payment-mode details. Optional.
    public let paymentModeDetails: ModeDetails?
    /// Subscription-mode details. Optional.
    public let subscriptionModeDetails: ModeDetails?
    /// Payment Intent state after confirmation. Optional.
    public let paymentIntent: PaymentIntent?
    /// Associated Payment Consent state after confirmation. Optional.
    public let paymentConsent: PaymentConsent?
    /// Catalog methods after the checkout is `REQUESTED`. Optional.
    public let availablePaymentMethods: [PaymentMethodTypeConfig]?
    /// Saved consents. Optional.
    public let paymentConsentList: [PaymentConsent]?
    /// Redirect return URL
    public let returnURL: URL?

    /// Checkout mode from the payer response. A value this SDK does not recognize is preserved.
    public enum Mode: Decodable, Equatable, RawRepresentable {
        case subscription
        case payment
        case setup
        case unknown(String)

        public var rawValue: String {
            switch self {
            case .subscription: "SUBSCRIPTION"
            case .payment: "PAYMENT"
            case .setup: "SETUP"
            case .unknown(let value): value
            }
        }

        public init?(rawValue: RawValue) {
            switch rawValue {
            case "SUBSCRIPTION": self = .subscription
            case "PAYMENT": self = .payment
            case "SETUP": self = .setup
            default: self = .unknown(rawValue)
            }
        }
    }

    /// Checkout type from the payer response. A value this SDK does not recognize is preserved.
    public enum CheckoutType: Decodable, Equatable, RawRepresentable {
        case payment
        case billing
        case unknown(String)

        public var rawValue: String {
            switch self {
            case .payment: "PAYMENT"
            case .billing: "BILLING"
            case .unknown(let value): value
            }
        }

        public init?(rawValue: String) {
            switch rawValue {
            case "PAYMENT": self = .payment
            case "BILLING": self = .billing
            default: self = .unknown(rawValue)
            }
        }
    }

    /// Checkout session status from the payer response. A value this SDK does not recognize is preserved.
    public enum Status: Decodable, Equatable, RawRepresentable {
        case open
        case requested
        case pending
        case completed
        case cancelled
        case expired
        case unknown(String)

        public var rawValue: String {
            switch self {
            case .open: "OPEN"
            case .requested: "REQUESTED"
            case .pending: "PENDING"
            case .completed: "COMPLETED"
            case .cancelled: "CANCELLED"
            case .expired: "EXPIRED"
            case .unknown(let value): value
            }
        }

        public init?(rawValue: String) {
            switch rawValue {
            case "OPEN": self = .open
            case "REQUESTED": self = .requested
            case "PENDING": self = .pending
            case "COMPLETED": self = .completed
            case "CANCELLED": self = .cancelled
            case "EXPIRED": self = .expired
            default: self = .unknown(rawValue)
            }
        }
    }

    /// Hosted checkout options.
    public struct UIOptions: Decodable, Equatable {
        /// Checkout button intent. A value this SDK does not recognize is preserved.
        public let submitType: SubmitType?
        /// Method-list layout. Optional.
        public let layout: Layout?

        public init(submitType: SubmitType? = nil, layout: Layout? = nil) {
            self.submitType = submitType
            self.layout = layout
        }

        /// `pay`, `book`, `subscribe`, or `save`. A value this SDK does not recognize is preserved.
        public enum SubmitType: Decodable, Equatable, RawRepresentable {
            case pay
            case book
            case subscribe
            case save
            case unknown(String)

            public var rawValue: String {
                switch self {
                case .pay: "pay"
                case .book: "book"
                case .subscribe: "subscribe"
                case .save: "save"
                case .unknown(let value): value
                }
            }

            public init?(rawValue: String) {
                switch rawValue {
                case "pay": self = .pay
                case "book": self = .book
                case "subscribe": self = .subscribe
                case "save": self = .save
                default: self = .unknown(rawValue)
                }
            }
        }

        /// Method-list layout from `uiOptions.layout`.
        public struct Layout: Decodable, Equatable {
            /// `tab` or `accordion`. A value this SDK does not recognize is preserved.
            public let paymentMethods: Style?

            public init(paymentMethods: Style? = nil) {
                self.paymentMethods = paymentMethods
            }

            /// Method list style. A value this SDK does not recognize is preserved.
            public enum Style: Decodable, Equatable, RawRepresentable {
                case tab
                case accordion
                case unknown(String)

                public var rawValue: String {
                    switch self {
                    case .tab: "tab"
                    case .accordion: "accordion"
                    case .unknown(let value): value
                    }
                }

                public init?(rawValue: String) {
                    switch rawValue {
                    case "tab": self = .tab
                    case "accordion": self = .accordion
                    default: self = .unknown(rawValue)
                    }
                }
            }
        }
    }

    /// Payment-method availability and payment options. Required on the response. Does not include `uiOptions`.
    public struct Configuration: Decodable, Equatable {
        /// Card capture and 3DS options. Optional.
        public let paymentMethodOptions: PaymentMethodOptions?
        /// Save-card and authorization options. Optional.
        public let paymentOptions: PaymentOptions?

        public init(
            paymentMethodOptions: PaymentMethodOptions? = nil,
            paymentOptions: PaymentOptions? = nil
        ) {
            self.paymentMethodOptions = paymentMethodOptions
            self.paymentOptions = paymentOptions
        }
    }

    /// Consent and authorization options nested under `configuration`.
    public struct PaymentOptions: Decodable, Equatable {
        /// `FINAL_AUTH` or `PRE_AUTH`. Optional.
        public let authorizationType: String?
        /// Card networks the shopper can pay with. Optional.
        public let supportedCardNetworks: [String]?
        /// Saved-payment-method behavior. Optional.
        public let paymentMethodSave: PaymentMethodSave?

        public init(
            authorizationType: String? = nil,
            supportedCardNetworks: [String]? = nil,
            paymentMethodSave: PaymentMethodSave? = nil
        ) {
            self.authorizationType = authorizationType
            self.supportedCardNetworks = supportedCardNetworks
            self.paymentMethodSave = paymentMethodSave
        }
    }

    /// Saved-payment-method behavior. Optional.
    public struct PaymentMethodSave: Decodable, Equatable {
        /// `ENABLED`, `DISABLED`, or `COLLECT_CONSENT`. Optional.
        public let mode: Mode?
        /// `customer` or `merchant`. Optional.
        public let nextTriggeredBy: NextTriggerBy?

        public init(mode: Mode? = nil, nextTriggeredBy: NextTriggerBy? = nil) {
            self.mode = mode
            self.nextTriggeredBy = nextTriggeredBy
        }

        private enum CodingKeys: String, CodingKey {
            case mode
            case nextTriggeredBy
        }

        public init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            self.init(
                mode: try container.decodeIfPresent(Mode.self, forKey: .mode),
                nextTriggeredBy: try container.decodeIfPresent(NextTriggerBy.self, forKey: .nextTriggeredBy)
            )
        }

        /// Whether the shopper can save a payment method. A value this SDK does not recognize is preserved.
        public enum Mode: Decodable, Equatable, RawRepresentable {
            case enabled
            case disabled
            case collectConsent
            case unknown(String)

            public var rawValue: String {
                switch self {
                case .enabled: "ENABLED"
                case .disabled: "DISABLED"
                case .collectConsent: "COLLECT_CONSENT"
                case .unknown(let value): value
                }
            }

            public init?(rawValue: String) {
                switch rawValue {
                case "ENABLED": self = .enabled
                case "DISABLED": self = .disabled
                case "COLLECT_CONSENT": self = .collectConsent
                default: self = .unknown(rawValue)
                }
            }
        }
    }

    /// Mode-specific ids. The object itself is optional.
    public struct ModeDetails: Decodable, Equatable {
        /// PA customer id for this mode. Optional.
        public let paymentCustomerId: String?
        /// Billing customer id on a subscription. Optional.
        public let billingCustomerExternalId: String?
    }

    /// Backend-resolved fields the payer must provide. The object is required.
    public struct DataCollection: Decodable, Equatable {
        /// Whether a billing address is required.
        public let billingAddress: Bool
        /// Whether a name is required.
        public let name: Bool
        /// Whether an email is required.
        public let email: Bool
        /// Whether a phone number is required.
        public let phoneNumber: Bool
        /// Whether a tax id is required.
        public let taxId: Bool

        public init(
            billingAddress: Bool = false,
            name: Bool = false,
            email: Bool = false,
            phoneNumber: Bool = false,
            taxId: Bool = false
        ) {
            self.billingAddress = billingAddress
            self.name = name
            self.email = email
            self.phoneNumber = phoneNumber
            self.taxId = taxId
        }
    }

    public init(
        sellerId: String,
        uiMode: String,
        mode: Mode,
        status: Status,
        expiresAt: String,
        configuration: Configuration,
        dataCollection: DataCollection,
        type: CheckoutType = .payment,
        locale: String? = nil,
        amount: Decimal? = nil,
        currency: String? = nil,
        ipCountryCode: String? = nil,
        clientSecret: String? = nil,
        customerId: String? = nil,
        paymentConsentId: String? = nil,
        uiOptions: UIOptions? = nil,
        customer: ContactInfo? = nil,
        paymentModeDetails: ModeDetails? = nil,
        subscriptionModeDetails: ModeDetails? = nil,
        paymentIntent: PaymentIntent? = nil,
        paymentConsent: PaymentConsent? = nil,
        availablePaymentMethods: [PaymentMethodTypeConfig]? = nil,
        paymentConsentList: [PaymentConsent]? = nil,
        returnURL: URL? = nil
    ) {
        self.sellerId = sellerId
        self.uiMode = uiMode
        self.mode = mode
        self.type = type
        self.status = status
        self.expiresAt = expiresAt
        self.locale = locale
        self.amount = amount
        self.currency = currency
        self.ipCountryCode = ipCountryCode
        self.clientSecret = clientSecret
        self.customerId = customerId
        self.paymentConsentId = paymentConsentId
        self.uiOptions = uiOptions
        self.configuration = configuration
        self.dataCollection = dataCollection
        self.customer = customer
        self.paymentModeDetails = paymentModeDetails
        self.subscriptionModeDetails = subscriptionModeDetails
        self.paymentIntent = paymentIntent
        self.paymentConsent = paymentConsent
        self.availablePaymentMethods = availablePaymentMethods
        self.paymentConsentList = paymentConsentList
        self.returnURL = returnURL
    }

    /// Accepts `type` `PAYMENT` with `mode` `PAYMENT` or `SETUP`.
    package func validateSupportedCheckout() throws {
        let supported = type == .payment && (mode == .payment || mode == .setup)
        guard supported else {
            throw Session.ValidationError.invalidCheckoutSession(
                "Checkout type \(type.rawValue) and mode \(mode.rawValue) is not currently supported by this SDK"
            )
        }
    }

    /// First non-empty customer id from the payer payload.
    var customerIdentifier: String? {
        let candidates = [
            customerId,
            paymentModeDetails?.paymentCustomerId,
            subscriptionModeDetails?.billingCustomerExternalId
        ]
        return candidates.compactMap { $0 }.first { !$0.isEmpty }
    }

    var preferredLocale: String? {
        let trimmed = locale?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let trimmed, !trimmed.isEmpty else { return nil }
        return trimmed
    }

    var shopperCountryCode: String? {
        if let code = Self.isoCountryCode(customer?.address?.countryCode) {
            return code
        }
        if let code = Self.isoCountryCode(ipCountryCode) {
            return code
        }
        return nil
    }

    /// Card scheme names the checkout form should offer.
    ///
    /// Prefers merchant `supportedCardNetworks`. Falls back to the `card` method's schemes.
    /// Appends Maestro when Mastercard is present and Maestro is absent.
    public var supportedCardSchemeNames: [String] {
        let names: [String]
        if let merchantNetworks = configuration.paymentOptions?.supportedCardNetworks, !merchantNetworks.isEmpty {
            names = merchantNetworks
        } else if let cardSchemes = availablePaymentMethods?
            .first(where: { $0.name.caseInsensitiveCompare(PaymentMethodKeys.card) == .orderedSame })?
            .cardSchemes,
            !cardSchemes.isEmpty {
            names = cardSchemes
        } else {
            return []
        }
        return Self.includingMaestroIfNeeded(names)
    }

    private static func includingMaestroIfNeeded(_ names: [String]) -> [String] {
        let containsMastercard = names.contains {
            $0.caseInsensitiveCompare("mastercard") == .orderedSame
        }
        let containsMaestro = names.contains {
            $0.caseInsensitiveCompare("maestro") == .orderedSame
        }
        guard containsMastercard && !containsMaestro else { return names }
        return names + ["maestro"]
    }

    private static func isoCountryCode(_ code: String?) -> String? {
        guard let code else { return nil }
        let normalized = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard NSLocale.isoCountryCodes.contains(normalized) else { return nil }
        return normalized
    }
}
