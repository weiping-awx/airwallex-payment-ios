//
//  Session+Extensions.swift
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

package extension Session {
    /// Resolves the raw preference without changing `lang`.
    var resolvedPaymentLanguage: AWXPaymentLanguage {
        resolvePaymentLanguage(lang)
    }

    /// Formatted session amount with currency code (e.g. for CVC total label).
    var totalAmountText: String {
        amount.formattedCurrency(
            code: currency,
            language: resolvedPaymentLanguage,
            countryCode: countryCode
        )
    }
}

package extension Decimal {
    /// Formats the decimal as a currency string using `language` and optional `countryCode` for locale formatting
    /// and `code` for the currency.
    func formattedCurrency(
        code: String,
        language: AWXPaymentLanguage = .english,
        countryCode: String? = nil
    ) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale.locale(language: language, countryCode: countryCode)
        formatter.currencyCode = code
        formatter.usesGroupingSeparator = true
        return formatter.string(from: self as NSDecimalNumber) ?? "\(self)"
    }
}

private extension Locale {
    static func locale(language: AWXPaymentLanguage, countryCode: String?) -> Locale {
        let base = language.rawValue
        guard let countryCode, !countryCode.isEmpty else {
            return Locale(identifier: base)
        }
        // Avoid appending a second region to identifiers that already carry one (e.g., "pt-BR", "pt-PT").
        let parts = base.split(separator: "-")
        if parts.count == 2, parts[1].count == 2 {
            return Locale(identifier: "\(parts[0])_\(countryCode)")
        }
        return Locale(identifier: "\(base)_\(countryCode)")
    }
}

public extension Session {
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

        let hasCheckoutSession = !(checkoutToken?.isEmpty ?? true)
            && !(clientSecret?.isEmpty ?? true)
        guard paymentIntent != nil || paymentIntentProvider != nil || hasCheckoutSession else {
            throw ValidationError.invalidPaymentIntent(
                "Payment intent, intent provider, or checkout token and client secret should exist"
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
                guard let amount = paymentIntent.amount, amount > 0 else {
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

    private func validate(paymentIntent: PaymentIntent?) throws {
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

        guard let clientSecret = paymentIntent.clientSecret, !clientSecret.isEmpty else {
            throw ValidationError.invalidPaymentIntent(
                "Client secret required"
            )
        }
    }

    var isExpressCheckout: Bool {
        paymentIntentProvider != nil
    }

    var shouldShowPayAsCta: Bool {
        amount > 0
    }
}
