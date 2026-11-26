//
//  CardNumberFormatter.swift
//  Airwallex
//
//  Created by Weiping Li on 2025/3/10.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import UIKit
#if canImport(AirwallexPayment)
import AirwallexCore
import AirwallexPayment
#endif

class CardNumberFormatter: UserInputFormatter {
    
    private(set) var currentBrand: CardBrand = CardBrand(rawValue: "")
    private(set) var candidates: [CardBrand]
    
    private(set) var maxLength: Int = CardValidator.maxLength(forCardNumber: "")
    
    init(currentBrand: CardBrand = CardBrand(rawValue: ""),
         candidates: [CardBrand] = CardBrand.allAvailable) {
        self.currentBrand = currentBrand
        self.candidates = candidates
    }
    
    func formatUserInput(_ textField: UITextField,
                         changeCharactersIn range: Range<String.Index>,
                         replacementString string: String) -> NSAttributedString {
        let userInput = textField.text?
            .replacingCharacters(in: range, with: string)
            .filterIllegalCharacters(in: .decimalDigits.inverted) ?? ""
        
        candidates = CardValidator.possibleBrands(forCardNumber: userInput)
        currentBrand = CardValidator.brand(forCardNumber: userInput)
        maxLength = CardValidator.maxLength(forCardNumber: userInput)
        let attributedText = formatText(
            userInput,
            brand: currentBrand,
            attributes: textField.defaultTextAttributes
        )
        return attributedText
    }
    
    private func formatText(_ text: String,
                            brand: CardBrand,
                            attributes: [NSAttributedString.Key: Any]) -> NSAttributedString {
        let attributedString = NSMutableAttributedString(
            string: text,
            attributes: attributes
        )
        let cardNumberFormat = CardValidator.cardNumberFormat(for: brand)
        var index = 0
        outerLoop: for segmentLength in cardNumberFormat {
            var segmentIndex = 0
            for _ in 0..<segmentLength {
                guard index < text.count else { break outerLoop }
                if index + 1 != attributedString.length && segmentIndex + 1 == segmentLength {
                    attributedString.addAttribute(.kern, value: 5, range: NSRange(location: index, length: 1))
                } else {
                    attributedString.addAttribute(.kern, value: 0, range: NSRange(location: index, length: 1))
                }
                index += 1
                segmentIndex += 1
            }
        }
        return attributedString
    }
}
