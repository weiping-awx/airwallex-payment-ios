//
//  RequestCheckoutResponse.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// Payload from `POST /api/v1/payer/checkout_sessions/request` and `POST /api/v1/payer/checkout_sessions/confirm`.
///
/// Wire keys are camelCase. Unknown keys are ignored.
public struct RequestCheckoutResponse: Decodable, Equatable {
    /// Seller id. Required.
    public let sellerId: String
    /// Hosted UI mode. Required.
    public let uiMode: String
    /// `SUBSCRIPTION`, `PAYMENT`, or `SETUP`. Required.
    public let mode: Mode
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

    /// Checkout mode from the payer response.
    public enum Mode: String, Decodable, Equatable {
        case subscription = "SUBSCRIPTION"
        case payment = "PAYMENT"
        case setup = "SETUP"
    }

    /// Checkout session status from the payer response.
    public enum Status: String, Decodable, Equatable {
        case open = "OPEN"
        case requested = "REQUESTED"
        case pending = "PENDING"
        case completed = "COMPLETED"
        case cancelled = "CANCELLED"
        case expired = "EXPIRED"
    }

    /// PA Payment Intent state returned by `checkout_sessions/confirm`.
    public struct PaymentIntent: Decodable, Equatable {
        /// Unique identifier for the Payment Intent.
        public let id: String
        /// Status of the Payment Intent (for example `REQUIRES_PAYMENT_METHOD`, `REQUIRES_CUSTOMER_ACTION`, `PENDING_REVIEW`, `REQUIRES_CAPTURE`, `PENDING`, `SUCCEEDED`, `CANCELLED`).
        public let status: String?
        /// Next action for merchant.
        public let nextAction: NextAction?
        /// Payment amount. This is the order amount you would like to charge your customer.
        public let amount: Decimal?
        /// Base amount before surcharge or FX quote.
        public let baseAmount: Decimal?
        /// Amount currency.
        public let currency: String?
        /// The unique identifier of the Customer who is paying for this Payment Intent.
        public let customerId: String?

        public init(
            id: String,
            status: String? = nil,
            nextAction: NextAction? = nil,
            amount: Decimal? = nil,
            baseAmount: Decimal? = nil,
            currency: String? = nil,
            customerId: String? = nil
        ) {
            self.id = id
            self.status = status
            self.nextAction = nextAction
            self.amount = amount
            self.baseAmount = baseAmount
            self.currency = currency
            self.customerId = customerId
        }
    }

    /// Hosted checkout options. Only `locale` and `colorBrand` are read.
    public struct UIOptions: Decodable, Equatable {
        /// UI locale. Optional.
        public let locale: String?
        /// Brand color, for example `#FC2EFF`. Optional.
        public let colorBrand: String?

        public init(locale: String? = nil, colorBrand: String? = nil) {
            self.locale = locale
            self.colorBrand = colorBrand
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
        public let authorizationType: AuthorizationType?
        /// Card networks the shopper can pay with. Optional.
        public let supportedCardNetworks: [String]?
        /// Saved-payment-method behavior. Optional.
        public let paymentMethodSave: PaymentMethodSave?

        public init(
            authorizationType: AuthorizationType? = nil,
            supportedCardNetworks: [String]? = nil,
            paymentMethodSave: PaymentMethodSave? = nil
        ) {
            self.authorizationType = authorizationType
            self.supportedCardNetworks = supportedCardNetworks
            self.paymentMethodSave = paymentMethodSave
        }

        /// Card authorization type.
        public enum AuthorizationType: String, Decodable, Equatable {
            case finalAuth = "FINAL_AUTH"
            case preAuth = "PRE_AUTH"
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
                nextTriggeredBy: try? container.decodeIfPresent(NextTriggerBy.self, forKey: .nextTriggeredBy)
            )
        }

        /// Whether the shopper can save a payment method.
        public enum Mode: String, Decodable, Equatable {
            case enabled = "ENABLED"
            case disabled = "DISABLED"
            case collectConsent = "COLLECT_CONSENT"
        }
    }

    /// Mode-specific ids. The object itself is optional.
    public struct ModeDetails: Decodable, Equatable {
        /// PA customer id for this mode. Optional.
        public let paymentCustomerId: String?
        /// Billing customer id on a subscription. Optional.
        public let billingCustomerExternalId: String?
    }

    /// One catalog payment method. `name`, `transactionCurrencies`, and `countryCodes` are required.
    public struct PaymentMethodTypeConfig: Decodable, Equatable {
        /// Payment method type, for example `card` or `ideal`. Required.
        public let name: String
        /// Catalog transaction currencies. Required.
        public let transactionCurrencies: [String]?
        /// Catalog countries for this method. Required.
        public let countryCodes: [String]?
        /// Present for `card`. Optional.
        public let cardSchemes: [String]?
        /// Present for methods such as SEPA. Optional.
        public let verificationMethods: [String]?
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
        locale: String? = nil,
        amount: Decimal? = nil,
        currency: String? = nil,
        ipCountryCode: String? = nil,
        clientSecret: String? = nil,
        customerId: String? = nil,
        paymentConsentId: String? = nil,
        uiOptions: UIOptions? = nil,
        configuration: Configuration,
        dataCollection: DataCollection,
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
        let candidates = [locale, uiOptions?.locale]
        return candidates.compactMap { value in
            let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let trimmed, !trimmed.isEmpty else { return nil }
            return trimmed
        }.first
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

    private static func isoCountryCode(_ code: String?) -> String? {
        guard let code else { return nil }
        let normalized = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard NSLocale.isoCountryCodes.contains(normalized) else { return nil }
        return normalized
    }
}
