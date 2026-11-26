//
//  CardValidator+Extensions.swift
//  Airwallex
//
//  Created by Weiping Li on 2025/1/9.
//  Copyright © 2025 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
import UIKit

package extension CardValidator {
    static func validate(
        card: Card,
        nameRequired: Bool,
        supportedSchemes: [CardBrand] = [],
        language: AWXPaymentLanguage = .english
    ) throws(AirwallexError) {
        do {
            try Self.validate(number: card.number, supportedSchemes: supportedSchemes, language: language)
        } catch {
            throw cardError(
                NSLocalizedString("Invalid card number", bundle: .payment.language(language), comment: "card validator error message"),
                underlyingError: error
            )
        }

        do {
            try Self.validate(expiryMonth: card.expiryMonth, expiryYear: card.expiryYear, language: language)
        } catch {
            throw cardError(
                NSLocalizedString("Invalid expires date", bundle: .payment.language(language), comment: "card validator error message"),
                underlyingError: error
            )
        }

        do {
            let brand = CardValidator.brand(forCardNumber: card.number ?? "")
            try validate(cvc: card.cvc, requiredLength: Self.cvcLength(for: brand), language: language)
        } catch {
            throw cardError(
                NSLocalizedString("Invalid CVC / CVV", bundle: .payment.language(language), comment: "card validator error message"),
                underlyingError: error
            )
        }

        // cardholder name can be nil or empty if not required by session.requireBillingContactFields
        if nameRequired {
            do {
                try validate(nameOnCard: card.name, language: language)
            } catch {
                throw cardError(
                    NSLocalizedString("Invalid name on card", bundle: .payment.language(language), comment: "card validator error message"),
                    underlyingError: error
                )
            }
        }
    }

    /// Validate card number.
    /// - Parameters:
    ///   - number: string composed of decimal digits
    ///   - supportedSchemes: supported schemes returned from server
    static func validate(
        number: String?,
        supportedSchemes: [CardBrand],
        language: AWXPaymentLanguage = .english
    ) throws(AirwallexError) {
        guard let number, !number.isEmpty else {
            throw cardError(NSLocalizedString("Card number is required", bundle: .payment.language(language), comment: "card validator error message"))
        }

        // Ensure the card number contains only decimal digits
        guard number.allSatisfy({ $0.isASCII && $0.isNumber }) else {
            throw cardError(NSLocalizedString("Card number must contain only digits", bundle: .payment.language(language), comment: "card validator error message"))
        }

        let brand = CardValidator.brand(forCardNumber: number)

        guard CardBrand.allAvailable.contains(brand) else {
            throw cardError(NSLocalizedString("Card not supported for payment", bundle: .payment.language(language), comment: "card validator error message"))
        }

        guard supportedSchemes.contains(brand) else {
            throw cardError(NSLocalizedString("Card not supported for payment", bundle: .payment.language(language), comment: "card validator error message"))
        }

        guard CardValidator.isValidCardLength(number) else {
            throw cardError(NSLocalizedString("Card number is invalid", bundle: .payment.language(language), comment: "card validator error message"))
        }

        // Validate card number using Luhn algorithm
        guard isValidLuhn(cardNumber: number) else {
            throw cardError(NSLocalizedString("Card number is invalid", bundle: .payment.language(language), comment: "card validator error message"))
        }
    }

    static func validate(
        expiryMonth: String?,
        expiryYear: String?,
        language: AWXPaymentLanguage = .english
    ) throws(AirwallexError) {
        guard let expiryMonth,
              !expiryMonth.isEmpty,
              let expiryYear,
              !expiryYear.isEmpty else {
            throw cardError(NSLocalizedString("Expiry date is required", bundle: .payment.language(language), comment: "card validator error message"))
        }

        guard let month = Int(expiryMonth),
              let year = Int(expiryYear),
              month > 0 && month <= 12 else {
            throw cardError(NSLocalizedString("Card’s expiration date is invalid", bundle: .payment.language(language), comment: "card validator error message"))
        }

        let calendar = Calendar(identifier: .gregorian)
        let date = Date()
        let currentYear = calendar.component(.year, from: date)
        let currentMonth = calendar.component(.month, from: date)

        guard (year == currentYear && month >= currentMonth) || year > currentYear else {
            throw cardError(NSLocalizedString("Card’s expiration date is invalid", bundle: .payment.language(language), comment: "card validator error message"))
        }
    }

    static func validate(
        cvc: String?,
        requiredLength: Int,
        language: AWXPaymentLanguage = .english
    ) throws(AirwallexError) {
        guard let cvc, !cvc.isEmpty else {
            throw cardError(NSLocalizedString("Security code is required", bundle: .payment.language(language), comment: "card validator error message"))
        }
        // Ensure the security code contains only decimal digits
        guard cvc.allSatisfy({ $0.isASCII && $0.isNumber }) else {
            throw cardError(NSLocalizedString("Security code must contain only digits", bundle: .payment.language(language), comment: "card validator error message"))
        }

        guard cvc.count == requiredLength else {
            throw cardError(NSLocalizedString("Security code is invalid", bundle: .payment.language(language), comment: "card validator error message"))
        }
    }

    static func validate(nameOnCard: String?, language: AWXPaymentLanguage = .english) throws(AirwallexError) {
        guard let nameOnCard, !nameOnCard.isEmpty else {
            throw cardError(NSLocalizedString("Please enter your card name", bundle: .payment.language(language), comment: "card validator error message"))
        }
    }

    private static func cardError(
        _ message: String,
        underlyingError: (any Error)? = nil,
        file: String = #fileID,
        function: String = #function,
        line: Int = #line
    ) -> AirwallexError {
        AirwallexError(
            code: .invalidCard,
            message: message,
            underlyingError: underlyingError,
            file: file,
            function: function,
            line: line
        )
    }

    /// Validates a card number using the Luhn algorithm.
    private static func isValidLuhn(cardNumber: String) -> Bool {
        let digits = cardNumber.compactMap { Int(String($0)) }

        guard digits.count == cardNumber.count else {
            return false
        }

        var sum = 0
        for (index, digit) in digits.enumerated().reversed() {
            let isOdd = (digits.count - 1 - index) % 2 == 1
            let value = isOdd ? digit * 2 : digit
            sum += value > 9 ? value - 9 : value
        }

        return sum % 10 == 0
    }
}
