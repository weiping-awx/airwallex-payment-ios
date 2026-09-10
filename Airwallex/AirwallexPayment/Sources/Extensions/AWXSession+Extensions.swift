//
//  AWXSession+Extensions.swift
//  Payment
//
//  Created by Weiping Li on 2025/3/25.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import Foundation
#if canImport(AirwallexCore)
import AirwallexCore
#endif

private let localizationComment = "session validation"

package func resolvePaymentLanguage(_ lang: String?) -> AWXPaymentLanguage {
    let trimmedLanguage = lang?.trimmingCharacters(in: .whitespacesAndNewlines)

    var preferences = Bundle.main.preferredLocalizations
    if let trimmedLanguage, !trimmedLanguage.isEmpty {
        preferences.insert(trimmedLanguage, at: 0)
    }

    let localization = Bundle.preferredLocalizations(
        from: Bundle.payment.localizations,
        forPreferences: preferences
    ).first

    return localization.flatMap(AWXPaymentLanguage.init(rawValue:)) ?? .english
}

package extension AWXSession {
    /// Resolves the raw preference without changing `lang`.
    var resolvedPaymentLanguage: AWXPaymentLanguage {
        resolvePaymentLanguage(lang)
    }

    /// Formatted session amount with currency code (e.g. for CVC total label).
    var totalAmountText: String {
        amount.string(withCurrencyCode: currency)
    }
}

public extension Session {
    enum ValidationError: LocalizedError, CustomNSError {
        case invalidPaymentIntent(String)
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
            case .invalidCustomerId(let message):
                return message
            case .invalidData(let message):
                return message
            case .invalidAmount(let message):
                return message
            }
        }
    }

    func validate() throws {
        guard NSLocale.isoCountryCodes.contains(countryCode) else {
            throw ValidationError.invalidData(
                "invalid country code: \(String(describing: countryCode))"
            )
        }

        guard NSLocale.isoCurrencyCodes.contains(currency) else {
            throw ValidationError.invalidData(
                "Invalid currency code: \(String(describing: currency)), ISO 4217 currency code required"
            )
        }

        guard paymentIntent != nil || paymentIntentProvider != nil else {
            throw ValidationError.invalidPaymentIntent(
                "Payment intent or intent provider should exist"
            )
        }
        if let paymentIntent {
            try validate(paymentIntent: paymentIntent)
            if let options = paymentConsentOptions {
                guard let customerId = customerId, !customerId.isEmpty else {
                    throw ValidationError.invalidCustomerId(
                        "Customer ID required"
                    )
                }
                try options.validate()
                if let currency = options.termsOfUse?.paymentCurrency {
                    guard paymentIntent.currency == currency else {
                        throw ValidationError.invalidData(
                            "There is a currency mismatch between the payment intent and the terms of use"
                        )
                    }
                }
            } else {
                guard paymentIntent.amount.doubleValue > 0 else {
                    throw ValidationError.invalidAmount(
                        "Amount should greater than 0 for one-off payment"
                    )
                }
            }
        }
        if let customerId = customerId {
            guard !customerId.isEmpty else {
                throw ValidationError.invalidCustomerId(
                    "Customer ID should never be empty string"
                )
            }
        }
    }

    private func validate(paymentIntent: AWXPaymentIntent?) throws {
        guard let paymentIntent else {
            throw ValidationError.invalidPaymentIntent(
                "Payment intent required"
            )
        }
        guard !paymentIntent.id.isEmpty else {
            throw ValidationError.invalidPaymentIntent(
                "Intent id required"
            )
        }

        guard !paymentIntent.clientSecret.isEmpty else {
            throw ValidationError.invalidPaymentIntent(
                "Client secret required"
            )
        }
    }

    var isExpressCheckout: Bool {
        paymentIntentProvider != nil
    }

    var shouldShowPayAsCta: Bool {
        amount.doubleValue > 0
    }
}
