//
//  SchemaFieldValidator.swift
//  AirwallexPaymentSheet
//
//  Created by Weiping Li on 30/7/25.
//  Copyright © 2025 Airwallex. All rights reserved.
//

#if canImport(AirwallexPayment)
import AirwallexCore
import AirwallexPayment
#endif
import Foundation

struct SchemaFieldValidator: UserInputValidator {

    let validation: SchemaField.Validation
    let displayName: String?
    let language: AWXPaymentLanguage

    init?(field: SchemaField, language: AWXPaymentLanguage = .english) {
        guard let validation = field.validations,
              validation.regex != nil || (validation.max ?? -1) > 0 else {
            return nil
        }
        self.validation = validation
        self.displayName = field.displayName.isEmpty ? nil : field.displayName
        self.language = language
    }

    func validateUserInput(_ text: String?) throws(AirwallexError) {
        guard let text else {
            throw AirwallexError(
                code: .invalidUserInput,
                message: NSLocalizedString("Invalid user input", bundle: .paymentSheet.language(language), comment: "invalid user input")
            )
        }

        if let max = validation.max, max > 0 {
            guard text.count <= max else {
                throw AirwallexError(
                    code: .invalidUserInput,
                    message: NSLocalizedString("Input is too long.", bundle: .paymentSheet.language(language), comment: "invalid user input")
                )
            }
        }

        if let pattern = validation.regex,
           let regex = try? NSRegularExpression(pattern: pattern) {
            let range = NSRange(location: 0, length: text.utf16.count)
            let matches = regex.matches(in: text, options: [], range: range)

            // Check if the entire string matches the regex
            let fullMatch = matches.first?.range.length == text.utf16.count
            guard fullMatch else {
                if let displayName {
                    let localizedFormat = NSLocalizedString("Invalid %@", bundle: .paymentSheet.language(language), comment: "user input validation")
                    throw AirwallexError(
                        code: .invalidUserInput,
                        message: String(format: localizedFormat, displayName.lowercased())
                    )
                } else {
                    throw AirwallexError(
                        code: .invalidUserInput,
                        message: NSLocalizedString("Invalid user input", bundle: .paymentSheet.language(language), comment: "invalid user input")
                    )
                }
            }
        }
    }
}
