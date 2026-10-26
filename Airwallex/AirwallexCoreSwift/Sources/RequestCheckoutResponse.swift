//
//  RequestCheckoutResponse.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// Payload from `POST /api/v1/payer/checkout_sessions/request`.
///
/// Wire keys are camelCase. Unknown keys are ignored.
package struct RequestCheckoutResponse: Decodable, Equatable {
    /// Seller id. Required.
    package let sellerId: String
    /// Hosted UI mode. Required.
    package let uiMode: String
    /// `SUBSCRIPTION`, `PAYMENT`, or `SETUP`. Required.
    package let mode: Mode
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
    /// Hosted checkout options. Optional.
    package let uiOptions: UIOptions?
    /// Payment-method availability, country restrictions, and payment options. Required.
    package let configuration: Configuration
    /// Backend-resolved collection requirements. Required. Inner booleans are always present.
    package let dataCollection: DataCollection
    /// Prefilled and resolved customer information. Optional.
    package let customer: Customer?
    /// Payment-mode details. Optional.
    package let paymentModeDetails: ModeDetails?
    /// Subscription-mode details. Optional.
    package let subscriptionModeDetails: ModeDetails?
    /// Catalog methods after the checkout is `REQUESTED`. Optional.
    package let availablePaymentMethods: [PaymentMethodTypeConfig]?
    /// Saved consents. Optional.
    package let paymentConsentList: [PaymentConsent]?
    /// Redirect return URL
    package let returnURL: URL?

    /// Checkout mode from the payer response.
    package enum Mode: String, Decodable, Equatable {
        case subscription = "SUBSCRIPTION"
        case payment = "PAYMENT"
        case setup = "SETUP"
    }

    /// Checkout session status from the payer response.
    package enum Status: String, Decodable, Equatable {
        case open = "OPEN"
        case requested = "REQUESTED"
        case pending = "PENDING"
        case completed = "COMPLETED"
        case cancelled = "CANCELLED"
        case expired = "EXPIRED"
    }

    /// Prefilled customer. Every field is optional.
    package struct Customer: Decodable, Equatable {
        /// Customer name. Optional.
        package let name: String?
        /// Customer email. Optional.
        package let email: String?
        /// Customer phone number. Optional.
        package let phoneNumber: String?
        /// Customer address. Optional.
        package let address: Address?

        package init(
            name: String? = nil,
            email: String? = nil,
            phoneNumber: String? = nil,
            address: Address? = nil
        ) {
            self.name = name
            self.email = email
            self.phoneNumber = phoneNumber
            self.address = address
        }
    }

    /// Customer address. Every field is optional.
    package struct Address: Decodable, Equatable {
        /// ISO country code. Optional.
        package let countryCode: String?
        /// State or province. Optional.
        package let state: String?
        /// City. Optional.
        package let city: String?
        /// Street. Optional.
        package let street: String?
        /// Postcode. Optional.
        package let postcode: String?

        package init(
            countryCode: String? = nil,
            state: String? = nil,
            city: String? = nil,
            street: String? = nil,
            postcode: String? = nil
        ) {
            self.countryCode = countryCode
            self.state = state
            self.city = city
            self.street = street
            self.postcode = postcode
        }
    }

    /// Payment method stored on a consent. `type` is required when the object is present.
    package struct PaymentMethod: Decodable, Equatable {
        /// Payment method type, for example `card`. Required.
        package let type: String
        /// Payment method id. Optional.
        package let id: String?
        /// Card details. Optional.
        package let card: Card?

        package init(type: String, id: String? = nil, card: Card? = nil) {
            self.type = type
            self.id = id
            self.card = card
        }
    }

    /// Card details on a saved consent. Every field is optional.
    package struct Card: Decodable, Equatable {
        /// Bank identification number. Optional.
        package let bin: String?
        /// Card brand. Optional.
        package let brand: String?
        /// Last four digits. Optional.
        package let last4: String?
        /// `PAN`, `EXTERNAL_NETWORK_TOKEN`, or `AIRWALLEX_NETWORK_TOKEN`. Optional.
        package let numberType: String?
        /// Expiration month. Optional.
        package let expiryMonth: String?
        /// Expiration year. Optional.
        package let expiryYear: String?
        /// Cardholder name. Optional.
        package let name: String?

        package init(
            bin: String? = nil,
            brand: String? = nil,
            last4: String? = nil,
            numberType: String? = nil,
            expiryMonth: String? = nil,
            expiryYear: String? = nil,
            name: String? = nil
        ) {
            self.bin = bin
            self.brand = brand
            self.last4 = last4
            self.numberType = numberType
            self.expiryMonth = expiryMonth
            self.expiryYear = expiryYear
            self.name = name
        }
    }

    /// One saved consent. Every field is optional.
    package struct PaymentConsent: Decodable, Equatable {
        /// Consent id. Optional.
        package let id: String?
        /// `customer` or `merchant`. Optional.
        package let nextTriggeredBy: String?
        /// Consent status. Optional.
        package let status: String?
        /// Saved payment method for this consent. Optional.
        package let paymentMethod: PaymentMethod?

        package init(
            id: String? = nil,
            nextTriggeredBy: String? = nil,
            status: String? = nil,
            paymentMethod: PaymentMethod? = nil
        ) {
            self.id = id
            self.nextTriggeredBy = nextTriggeredBy
            self.status = status
            self.paymentMethod = paymentMethod
        }
    }

    /// Hosted checkout options. Only `locale` and `colorBrand` are read.
    package struct UIOptions: Decodable, Equatable {
        /// UI locale. Optional.
        package let locale: String?
        /// Brand color, for example `#FC2EFF`. Optional.
        package let colorBrand: String?

        package init(locale: String? = nil, colorBrand: String? = nil) {
            self.locale = locale
            self.colorBrand = colorBrand
        }
    }

    /// Payment-method availability and payment options. Required on the response. Does not include `uiOptions`.
    package struct Configuration: Decodable, Equatable {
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

    /// Card payment options nested under `configuration`.
    package struct PaymentMethodOptions: Decodable, Equatable {
        /// Whether card payments are captured automatically. Optional.
        package let autoCapture: Bool?

        package init(autoCapture: Bool? = nil) {
            self.autoCapture = autoCapture
        }
    }

    /// Consent and authorization options nested under `configuration`.
    package struct PaymentOptions: Decodable, Equatable {
        /// `FINAL_AUTH` or `PRE_AUTH`. Optional.
        package let authorizationType: AuthorizationType?
        /// Card networks the shopper can pay with. Optional.
        package let supportedCardNetworks: [String]?
        /// Saved-payment-method behavior. Optional.
        package let paymentMethodSave: PaymentMethodSave?

        package init(
            authorizationType: AuthorizationType? = nil,
            supportedCardNetworks: [String]? = nil,
            paymentMethodSave: PaymentMethodSave? = nil
        ) {
            self.authorizationType = authorizationType
            self.supportedCardNetworks = supportedCardNetworks
            self.paymentMethodSave = paymentMethodSave
        }

        /// Card authorization type.
        package enum AuthorizationType: String, Decodable, Equatable {
            case finalAuth = "FINAL_AUTH"
            case preAuth = "PRE_AUTH"
        }
    }

    /// Saved-payment-method behavior. Optional.
    package struct PaymentMethodSave: Decodable, Equatable {
        /// `ENABLED`, `DISABLED`, or `COLLECT_CONSENT`. Optional.
        package let mode: Mode?
        /// `customer` or `merchant`. Optional.
        package let nextTriggeredBy: NextTriggerBy?

        package init(mode: Mode? = nil, nextTriggeredBy: NextTriggerBy? = nil) {
            self.mode = mode
            self.nextTriggeredBy = nextTriggeredBy
        }

        /// Whether the shopper can save a payment method.
        package enum Mode: String, Decodable, Equatable {
            case enabled = "ENABLED"
            case disabled = "DISABLED"
            case collectConsent = "COLLECT_CONSENT"
        }
    }

    /// Mode-specific ids. The object itself is optional.
    package struct ModeDetails: Decodable, Equatable {
        /// PA customer id for this mode. Optional.
        package let paymentCustomerId: String?
        /// Billing customer id on a subscription. Optional.
        package let billingCustomerExternalId: String?
    }

    /// One catalog payment method. `name`, `transactionCurrencies`, and `countryCodes` are required.
    package struct PaymentMethodTypeConfig: Decodable, Equatable {
        /// Payment method type, for example `card` or `ideal`. Required.
        package let name: String
        /// Catalog transaction currencies. Required.
        package let transactionCurrencies: [String]?
        /// Catalog countries for this method. Required.
        package let countryCodes: [String]?
        /// Present for `card`. Optional.
        package let cardSchemes: [String]?
        /// Present for methods such as SEPA. Optional.
        package let verificationMethods: [String]?
    }

    /// Backend-resolved fields the payer must provide. The object is required.
    package struct DataCollection: Decodable, Equatable {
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
    }

    package init(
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
        uiOptions: UIOptions? = nil,
        configuration: Configuration,
        dataCollection: DataCollection,
        customer: Customer? = nil,
        paymentModeDetails: ModeDetails? = nil,
        subscriptionModeDetails: ModeDetails? = nil,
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
        self.uiOptions = uiOptions
        self.configuration = configuration
        self.dataCollection = dataCollection
        self.customer = customer
        self.paymentModeDetails = paymentModeDetails
        self.subscriptionModeDetails = subscriptionModeDetails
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
