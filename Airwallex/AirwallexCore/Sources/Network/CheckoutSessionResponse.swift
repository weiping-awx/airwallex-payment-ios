//
//  CheckoutSessionResponse.swift
//  AirwallexCore
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// Payload from `POST /api/v1/payer/checkout_sessions/request`.
///
/// Wire keys are camelCase. Unknown keys are ignored.
package struct CheckoutSessionResponse: Decodable, Equatable, Sendable {
    /// Seller id. Required.
    package let sellerId: String
    /// `SUBSCRIPTION`, `PAYMENT`, or `SETUP`. Required.
    package let mode: Mode
    /// `PAYMENT` or `BILLING`. Required.
    package let type: CheckoutType
    /// `OPEN`, `REQUESTED`, `PENDING`, `COMPLETED`, `CANCELLED`, or `EXPIRED`. Required.
    package let status: Status
    /// ISO-8601 instant. Required.
    package let expiresAt: String
    /// Checkout locale. Optional.
    package let locale: String?
    /// Current shopper payable amount. May include surcharge or a currency-switcher quote. Optional.
    package let amount: Decimal?
    /// Current shopper payment currency. Optional.
    package let currency: String?
    /// Shopper country from checkout UI.
    package let ipCountryCode: String?
    /// PA client secret used by checkout.
    package let clientSecret: String?
    /// PA customer id. Optional.
    package let customerId: String?
    /// Unique identifier of the Payment Consent related to this Payment Intent.
    package let paymentConsentId: String?
    /// Hosted checkout options. Optional.
    package let uiOptions: UIOptions?
    /// Payment-method availability, country restrictions, and payment options. Required.
    package let configuration: Configuration
    /// Backend-resolved collection requirements. Required. Inner booleans are always present.
    package let dataCollection: DataCollection
    /// Prefilled and resolved customer information. Optional.
    package let customer: ContactInfo?
    /// Merchant legal entity information. Optional.
    package let legalEntity: LegalEntity?
    /// Payment Intent data configured on the checkout session. Optional.
    package let paymentIntentData: PaymentIntentData?
    /// Payment Intent state after confirmation. Optional.
    package let paymentIntent: PaymentIntent?
    /// Associated Payment Consent state after confirmation. Optional.
    package let paymentConsent: PaymentConsent?
    /// Catalog methods after the checkout is `REQUESTED`. Optional.
    package let availablePaymentMethods: [PaymentMethodTypeConfig]?
    /// Saved consents. Optional.
    package let paymentConsentList: [PaymentConsent]?
    /// Redirect return URL
    package let returnURL: URL?

    /// Checkout mode from the payer response. A value this SDK does not recognize is preserved.
    package enum Mode: Decodable, Equatable, Sendable, RawRepresentable {
        case subscription
        case payment
        case setup
        case unknown(String)

        package var rawValue: String {
            switch self {
            case .subscription: "SUBSCRIPTION"
            case .payment: "PAYMENT"
            case .setup: "SETUP"
            case .unknown(let value): value
            }
        }

        package init?(rawValue: RawValue) {
            switch rawValue {
            case "SUBSCRIPTION": self = .subscription
            case "PAYMENT": self = .payment
            case "SETUP": self = .setup
            default: self = .unknown(rawValue)
            }
        }
    }

    /// Checkout type from the payer response. A value this SDK does not recognize is preserved.
    package enum CheckoutType: Decodable, Equatable, Sendable, RawRepresentable {
        case payment
        case billing
        case unknown(String)

        package var rawValue: String {
            switch self {
            case .payment: "PAYMENT"
            case .billing: "BILLING"
            case .unknown(let value): value
            }
        }

        package init?(rawValue: String) {
            switch rawValue {
            case "PAYMENT": self = .payment
            case "BILLING": self = .billing
            default: self = .unknown(rawValue)
            }
        }
    }

    /// Checkout session status from the payer response. A value this SDK does not recognize is preserved.
    package enum Status: Decodable, Equatable, Sendable, RawRepresentable {
        case open
        case requested
        case pending
        case completed
        case cancelled
        case expired
        case unknown(String)

        package var rawValue: String {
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

        package init?(rawValue: String) {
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
    package struct UIOptions: Decodable, Equatable, Sendable {
        /// Checkout button intent. A value this SDK does not recognize is preserved.
        package let submitType: SubmitType?
        /// Method-list layout. Optional.
        package let layout: Layout?

        package init(submitType: SubmitType? = nil, layout: Layout? = nil) {
            self.submitType = submitType
            self.layout = layout
        }

        /// Method-list layout from `uiOptions.layout`.
        package struct Layout: Decodable, Equatable, Sendable {
            /// `tab` or `accordion`. A value this SDK does not recognize is preserved.
            package let type: Style?

            package init(type: Style? = nil) {
                self.type = type
            }

            /// Method list style. A value this SDK does not recognize is preserved.
            package enum Style: Decodable, Equatable, Sendable, RawRepresentable {
                case tab
                case accordion
                case unknown(String)

                package var rawValue: String {
                    switch self {
                    case .tab: "tab"
                    case .accordion: "accordion"
                    case .unknown(let value): value
                    }
                }

                package init?(rawValue: String) {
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
    package struct Configuration: Decodable, Equatable, Sendable {
        /// Card capture and 3DS options. Optional.
        package let paymentMethodOptions: PaymentMethodOptions?
        /// Save-card and authorization options. Optional.
        package let paymentOptions: PaymentOptions?

        package init(
            paymentMethodOptions: PaymentMethodOptions? = nil,
            paymentOptions: PaymentOptions? = nil
        ) {
            self.paymentMethodOptions = paymentMethodOptions
            self.paymentOptions = paymentOptions
        }
    }

    /// Consent and authorization options nested under `configuration`.
    package struct PaymentOptions: Decodable, Equatable, Sendable {
        /// `FINAL_AUTH` or `PRE_AUTH`. Optional.
        package let authorizationType: String?
        /// Card networks the shopper can pay with. Optional.
        package let supportedCardNetworks: [CardBrand]?
        /// Saved-payment-method behavior. Optional.
        package let paymentMethodSave: PaymentMethodSave?

        package init(
            authorizationType: String? = nil,
            supportedCardNetworks: [CardBrand]? = nil,
            paymentMethodSave: PaymentMethodSave? = nil
        ) {
            self.authorizationType = authorizationType
            self.supportedCardNetworks = supportedCardNetworks
            self.paymentMethodSave = paymentMethodSave
        }
    }

    /// Saved-payment-method behavior. Optional.
    package struct PaymentMethodSave: Decodable, Equatable, Sendable {
        /// `ENABLED`, `DISABLED`, or `COLLECT_CONSENT`. Optional.
        package let mode: Mode?
        /// `customer` or `merchant`. Optional.
        package let nextTriggeredBy: NextTriggerBy?

        package init(mode: Mode? = nil, nextTriggeredBy: NextTriggerBy? = nil) {
            self.mode = mode
            self.nextTriggeredBy = nextTriggeredBy
        }

        private enum CodingKeys: String, CodingKey {
            case mode
            case nextTriggeredBy
        }

        package init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            let rawNextTriggeredBy = try container.decodeIfPresent(String.self, forKey: .nextTriggeredBy)
            self.init(
                mode: try container.decodeIfPresent(Mode.self, forKey: .mode),
                nextTriggeredBy: rawNextTriggeredBy.map { NextTriggerBy(rawValue: $0.lowercased()) }
            )
        }

        /// Whether the shopper can save a payment method. A value this SDK does not recognize is preserved.
        package enum Mode: Decodable, Equatable, Sendable, RawRepresentable {
            case enabled
            case disabled
            case collectConsent
            case unknown(String)

            package var rawValue: String {
                switch self {
                case .enabled: "ENABLED"
                case .disabled: "DISABLED"
                case .collectConsent: "COLLECT_CONSENT"
                case .unknown(let value): value
                }
            }

            package init?(rawValue: String) {
                switch rawValue {
                case "ENABLED": self = .enabled
                case "DISABLED": self = .disabled
                case "COLLECT_CONSENT": self = .collectConsent
                default: self = .unknown(rawValue)
                }
            }
        }
    }

    /// Backend-resolved fields the payer must provide. The object is required.
    package struct DataCollection: Decodable, Equatable, Sendable {
        /// Whether a billing address is required.
        package let billingAddress: Bool
        /// Whether a name is required.
        package let name: Bool
        /// Whether an email is required.
        package let email: Bool
        /// Whether a phone number is required.
        package let phoneNumber: Bool
        /// Whether a tax id is required.
        package let taxId: Bool

        package init(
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

    /// Merchant legal entity information from `legalEntity`.
    package struct LegalEntity: Decodable, Equatable, Sendable {
        /// Legal entity name. Optional.
        package let name: String?

        package init(name: String? = nil) {
            self.name = name
        }
    }

    /// Payment Intent data from `paymentIntentData`.
    package struct PaymentIntentData: Decodable, Equatable, Sendable {
        /// Descriptor that will display to the customer on their bank statement. Maximum length is 32.
        package let descriptor: String?

        package init(descriptor: String? = nil) {
            self.descriptor = descriptor
        }
    }

    package init(
        sellerId: String,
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
        legalEntity: LegalEntity? = nil,
        paymentIntentData: PaymentIntentData? = nil,
        paymentIntent: PaymentIntent? = nil,
        paymentConsent: PaymentConsent? = nil,
        availablePaymentMethods: [PaymentMethodTypeConfig]? = nil,
        paymentConsentList: [PaymentConsent]? = nil,
        returnURL: URL? = nil
    ) {
        self.sellerId = sellerId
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
        self.legalEntity = legalEntity
        self.paymentIntentData = paymentIntentData
        self.paymentIntent = paymentIntent
        self.paymentConsent = paymentConsent
        self.availablePaymentMethods = availablePaymentMethods
        self.paymentConsentList = paymentConsentList
        self.returnURL = returnURL
    }
}
