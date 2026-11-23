//
//  CardExpiryValidator.swift
//  Airwallex
//
//  Created by Weiping Li on 2025/3/7.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import Foundation
#if canImport(AirwallexPayment)
import AirwallexCore
import AirwallexPayment
#endif

struct CardExpiryValidator: UserInputValidator {
    let language: AWXPaymentLanguage

    init(language: AWXPaymentLanguage = .english) {
        self.language = language
    }

    func validateUserInput(_ text: String?) throws(AirwallexError) {
        guard let text, !text.isEmpty else {
            throw AirwallexError(
                code: .invalidCard,
                message: NSLocalizedString("Expiry date is required", bundle: .paymentSheet.language(language), comment: "user input validation")
            )
        }
        let components = text.components(separatedBy: "/")
        guard text.count == 5, components.count == 2 else {
            throw AirwallexError(
                code: .invalidCard,
                message: NSLocalizedString("Card’s expiration date is invalid", bundle: .paymentSheet.language(language), comment: "user input validation")
            )
        }
        let expiryYear = "20\(components.last?.suffix(2) ?? "00")"
        try CardValidator.validate(
            expiryMonth: components.first,
            expiryYear: expiryYear,
            language: language
        )
    }
}
