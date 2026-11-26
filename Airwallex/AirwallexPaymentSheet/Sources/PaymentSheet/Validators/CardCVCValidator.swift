//
//  CardCVCValidator.swift
//  Airwallex
//
//  Created by Weiping Li on 2025/3/7.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import Foundation
import UIKit
#if canImport(AirwallexPayment)
import AirwallexCore
import AirwallexPayment
#endif

struct CardCVCValidator: UserInputValidator, UserInputFormatter {
    
    var maxLength: Int {
        lengthGetter?() ?? fixedLength ?? CardValidator.cvcLength(for: CardBrand(rawValue: ""))
    }
    
    private let fixedLength: Int?
    private let lengthGetter: (() -> Int)?
    private let language: AWXPaymentLanguage
    
    init(maxLength: Int,
         language: AWXPaymentLanguage = .english) {
        self.fixedLength = maxLength
        self.lengthGetter = nil
        self.language = language
    }
    
    init(maxLengthGetter: @escaping (() -> Int),
         language: AWXPaymentLanguage = .english) {
        self.fixedLength = nil
        self.lengthGetter = maxLengthGetter
        self.language = language
    }
    
    func validateUserInput(_ text: String?) throws(AirwallexError) {
        let cvcLength = lengthGetter?() ?? fixedLength ?? CardValidator.cvcLength(for: CardBrand(rawValue: ""))
        try CardValidator.validate(
            cvc: text,
            requiredLength: cvcLength,
            language: language
        )
    }
    
    func formatUserInput(_ textField: UITextField,
                         changeCharactersIn range: Range<String.Index>,
                         replacementString string: String) -> NSAttributedString {
        let userInput = (textField.text ?? "")
            .replacingCharacters(in: range, with: string)
            .filterIllegalCharacters(in: .decimalDigits.inverted)
        let attributedText = NSAttributedString(string: userInput, attributes: textField.defaultTextAttributes)
        return attributedText
    }
}

extension CardCVCValidator {
    init(brand: CardBrand?,
         language: AWXPaymentLanguage = .english) {
        let cvcLength = CardValidator.cvcLength(for: brand ?? CardBrand(rawValue: ""))
        self.init(maxLength: cvcLength, language: language)
    }
}
