//
//  CardNumberValidator.swift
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

struct CardNumberValidator: UserInputValidator {
    
    let supportedCardSchemes: [CardBrand]
    let language: PaymentLanguage

    init(supportedCardSchemes: [CardBrand],
         language: PaymentLanguage = .english) {
        self.supportedCardSchemes = supportedCardSchemes
        self.language = language
    }
    
    func validateUserInput(_ text: String?) throws(AirwallexError) {
        try CardValidator.validate(
            number: text,
            supportedSchemes: supportedCardSchemes,
            language: language
        )
    }
}
