//
//  CreateCheckoutSessionRequest.swift
//  Examples
//
//  Created by Airwallex on 2026/12/8.
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Airwallex
import Foundation

struct CreateCheckoutSessionRequest: Encodable {
    let requestID: String
    let uiMode: String
    let accountID: String
    let currency: String
    let mode: CheckoutSessionMode
    let customerData: CheckoutSessionCustomerData?
    let customerDataCollection: CheckoutSessionCustomerDataCollection?
    let customerID: String?
    let lineItems: [CheckoutSessionLineItem]?
    let locale: String
    let paymentIntentData: CheckoutSessionPaymentIntentData?
    let paymentOptions: CheckoutSessionPaymentOptions?
    let returnURL: String?
    let uiOptions: CheckoutSessionUIOptions?

    init(
        accountID: String,
        currency: String,
        mode: CheckoutSessionMode,
        customerData: CheckoutSessionCustomerData? = nil,
        customerDataCollection: CheckoutSessionCustomerDataCollection? = nil,
        customerID: String? = nil,
        lineItems: [CheckoutSessionLineItem]? = nil,
        locale: String = CheckoutSessionLocale.normalize(sdkLang: nil),
        paymentIntentData: CheckoutSessionPaymentIntentData? = nil,
        paymentOptions: CheckoutSessionPaymentOptions? = nil,
        returnURL: String? = nil,
        uiOptions: CheckoutSessionUIOptions? = nil
    ) {
        self.requestID = UUID().uuidString
        self.uiMode = "ELEMENTS"
        self.accountID = accountID
        self.currency = currency
        self.mode = mode
        self.customerData = customerData
        self.customerDataCollection = customerDataCollection
        self.customerID = customerID
        self.lineItems = lineItems
        self.locale = locale
        self.paymentIntentData = paymentIntentData
        self.paymentOptions = paymentOptions
        self.returnURL = returnURL
        self.uiOptions = uiOptions
    }

    static func fromExamplesKeys(
        paymentMethodTypes: [String]? = nil,
        allowedCardNetworks: [CardBrand]? = nil
    ) throws -> CreateCheckoutSessionRequest {
        let accountID = ExamplesKeys.accountId?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty ?? ""
        let mode = ExamplesKeys.checkoutSessionMode
        let currency = ExamplesKeys.currency.trimmingCharacters(in: .whitespacesAndNewlines)
        let customerID = ExamplesKeys.customerId?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        let returnURL = ExamplesKeys.returnUrl.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        let locale = CheckoutSessionLocale.normalize(sdkLang: ExamplesKeys.sdkLang)

        let lineItems: [CheckoutSessionLineItem]?
        let paymentIntentData: CheckoutSessionPaymentIntentData?
        if mode == .payment {
            let amount = Decimal(string: ExamplesKeys.amount) ?? 0
            lineItems = [
                CheckoutSessionLineItem(
                    quantity: 1,
                    price: CheckoutSessionPrice(
                        currency: currency,
                        unitAmount: amount,
                        product: CheckoutSessionProduct(
                            name: "Sample order",
                            unit: "piece"
                        )
                    )
                )
            ]
            paymentIntentData = CheckoutSessionPaymentIntentData(
                descriptor: "Airwallex Demo",
                merchantOrderID: nil,
                shipping: DemoDataSource.createOrder().shipping
            )
        } else {
            lineItems = nil
            paymentIntentData = nil
        }

        let customerData: CheckoutSessionCustomerData?
        if customerID == nil, mode == .payment {
            let data = CheckoutSessionCustomerData(
                countryCode: ExamplesKeys.countryCode.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty,
                email: ExamplesKeys.customerEmail?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty,
                name: ExamplesKeys.customerName?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty,
                phoneNumber: ExamplesKeys.customerPhone?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
            )
            customerData = data.isEmpty ? nil : data
        } else {
            customerData = nil
        }

        let customerDataCollection = CheckoutSessionCustomerDataCollection(
            billingAddress: ExamplesKeys.requiresAddress ? "REQUIRED" : "AUTO",
            email: ExamplesKeys.requiresEmail ? "REQUIRED" : "AUTO",
            name: ExamplesKeys.requiresName ? "REQUIRED" : "AUTO",
            phoneNumber: ExamplesKeys.requiresPhone ? "REQUIRED" : "AUTO"
        )

        let uiOptions = CheckoutSessionUIOptions(
            layout: CheckoutSessionUILayout(paymentMethods: ExamplesKeys.paymentLayout.rawValue),
            submitType: ExamplesKeys.checkoutSubmitType
        )

        let nextTriggeredBy = ExamplesKeys.nextTriggerByType.rawValue.uppercased()
        let paymentMethodSave: CheckoutSessionPaymentMethodSave?
        switch mode {
        case .setup:
            paymentMethodSave = CheckoutSessionPaymentMethodSave(
                mode: nil,
                nextTriggeredBy: nextTriggeredBy
            )
        case .payment:
            switch ExamplesKeys.methodSaveMode {
            case .omitted:
                paymentMethodSave = nil
            case .disabled:
                paymentMethodSave = CheckoutSessionPaymentMethodSave(
                    mode: MethodSaveMode.disabled.rawValue,
                    nextTriggeredBy: nil
                )
            case .collectConsent:
                paymentMethodSave = CheckoutSessionPaymentMethodSave(
                    mode: MethodSaveMode.collectConsent.rawValue,
                    nextTriggeredBy: nextTriggeredBy
                )
            case .enabled:
                paymentMethodSave = CheckoutSessionPaymentMethodSave(
                    mode: MethodSaveMode.enabled.rawValue,
                    nextTriggeredBy: nextTriggeredBy
                )
            }
        }

        let networks: [String]?
        if mode == .payment, let allowedCardNetworks, !allowedCardNetworks.isEmpty {
            networks = allowedCardNetworks.map(\.rawValue)
        } else {
            networks = nil
        }

        let methodTypes = (paymentMethodTypes?.isEmpty == false) ? paymentMethodTypes : nil

        let paymentOptions = CheckoutSessionPaymentOptions(
            allowedCardNetworks: networks,
            autoCapture: mode == .payment ? ExamplesKeys.autoCapture : nil,
            card: ExamplesKeys.force3DS ? .init(threeDSAction: "FORCE_3DS") : nil,
            paymentMethodSave: paymentMethodSave,
            paymentMethodTypes: methodTypes
        )

        return CreateCheckoutSessionRequest(
            accountID: accountID,
            currency: currency,
            mode: mode,
            customerData: customerData,
            customerDataCollection: customerDataCollection,
            customerID: customerID,
            lineItems: lineItems,
            locale: locale,
            paymentIntentData: paymentIntentData,
            paymentOptions: paymentOptions,
            returnURL: returnURL,
            uiOptions: uiOptions
        )
    }
}

struct CheckoutSessionLineItem: Encodable {
    let quantity: Int
    let price: CheckoutSessionPrice
}

struct CheckoutSessionPrice: Encodable {
    let currency: String
    let unitAmount: Decimal
    let product: CheckoutSessionProduct
}

struct CheckoutSessionProduct: Encodable {
    let name: String
    let unit: String?
}

struct CheckoutSessionPaymentIntentData: Encodable {
    let descriptor: String?
    let merchantOrderID: String?
    let shipping: Shipping?
}

struct CheckoutSessionCustomerData: Encodable {
    let countryCode: String?
    let email: String?
    let name: String?
    let phoneNumber: String?

    var isEmpty: Bool {
        countryCode == nil && email == nil && name == nil && phoneNumber == nil
    }
}

struct CheckoutSessionCustomerDataCollection: Encodable {
    let billingAddress: String
    let email: String
    let name: String
    let phoneNumber: String
}

struct CheckoutSessionUIOptions: Encodable {
    let layout: CheckoutSessionUILayout?
    let submitType: SubmitType?
}

struct CheckoutSessionUILayout: Encodable {
    let paymentMethods: String
}

struct CheckoutSessionPaymentOptions: Encodable {
    struct CardOptions: Encodable {
        let threeDSAction: String
    }

    let allowedCardNetworks: [String]?
    let autoCapture: Bool?
    let card: CardOptions?
    let paymentMethodSave: CheckoutSessionPaymentMethodSave?
    let paymentMethodTypes: [String]?
}

struct CheckoutSessionPaymentMethodSave: Encodable {
    let mode: String?
    let nextTriggeredBy: String?
}

struct CheckoutSession: Decodable, Equatable {
    enum Status: Decodable, Equatable, RawRepresentable {
        case active
        case completed
        case cancelled
        case expired
        case unknown(String)

        var rawValue: String {
            switch self {
            case .active: "ACTIVE"
            case .completed: "COMPLETED"
            case .cancelled: "CANCELLED"
            case .expired: "EXPIRED"
            case .unknown(let value): value
            }
        }

        init?(rawValue: String) {
            switch rawValue {
            case "ACTIVE": self = .active
            case "COMPLETED": self = .completed
            case "CANCELLED": self = .cancelled
            case "EXPIRED": self = .expired
            default: self = .unknown(rawValue)
            }
        }
    }

    let id: String
    let status: Status
    let clientSecret: String?
}

enum CheckoutSessionLocale {
    private static let supportedLanguages: Set<String> = [
        "de", "en", "es", "fr", "ja", "ko", "pt", "ru", "zh", "zh-HK"
    ]

    static func normalize(sdkLang: String?, fallbackLocale: Locale = .current) -> String {
        let locale: Locale
        if let sdkLang = sdkLang?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty {
            locale = Locale(identifier: sdkLang)
        } else {
            locale = fallbackLocale
        }

        let language = locale.languageCode?.lowercased() ?? "en"
        let candidate: String
        if language == "zh" {
            let script = locale.scriptCode
            let region = locale.regionCode?.uppercased()
            let isTraditional = script == "Hant" || ["HK", "TW", "MO"].contains(region ?? "")
            candidate = isTraditional ? "zh-HK" : "zh"
        } else {
            candidate = language
        }

        return supportedLanguages.contains(candidate) ? candidate : "en"
    }
}
