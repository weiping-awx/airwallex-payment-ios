//
//  AWXCardValidatorExtensionTests.swift
//  PaymentTests
//
//  Created by Weiping Li on 2025/4/2.
//  Copyright © 2025 Airwallex. All rights reserved.
//

@testable import AirwallexCore
@testable import AirwallexPayment
import UIKit
import XCTest

class AWXCardValidatorExtensionTests: XCTestCase {
    
    let visaScheme = CardBrand.visa
    let amexScheme = CardBrand.amex
    
    func testValidateCardNumber_withSchemes() {
        let validCardNumber = "4111111111111111" // Example of a valid Visa card number
        XCTAssertNoThrow(try CardValidator.validate(number: validCardNumber, supportedSchemes: [visaScheme]))
        XCTAssertThrowsError(try CardValidator.validate(number: validCardNumber, supportedSchemes: [amexScheme]))
    }

    func testValidateCardNumber_invalidLength() {
        let cardNumber = "4234567890123456"
        XCTAssertNoThrow(try CardValidator.validate(number: cardNumber, supportedSchemes: [visaScheme]))
        XCTAssertThrowsError(try CardValidator.validate(number: String(cardNumber.dropLast()), supportedSchemes: [amexScheme]))
        XCTAssertThrowsError(try CardValidator.validate(number: cardNumber + "666", supportedSchemes: [amexScheme]))
    }
    
    func testValidateCardNumber_illegalCharacter() {
        XCTAssertThrowsError(try CardValidator.validate(number: "411111111111111_", supportedSchemes: [visaScheme]))
        XCTAssertThrowsError(try CardValidator.validate(number: "41111111111 111 ", supportedSchemes: [visaScheme]))
    }
    
    func testValidateExpiry() {
        // Valid expiry dates
        XCTAssertNoThrow(try CardValidator.validate(expiryMonth: "12", expiryYear: "2030"))
        
        // Invalid expiry month
        XCTAssertThrowsError(try CardValidator.validate(expiryMonth: "13", expiryYear: "2030"))
        XCTAssertThrowsError(try CardValidator.validate(expiryMonth: "00", expiryYear: "2030"))
        XCTAssertThrowsError(try CardValidator.validate(expiryMonth: nil, expiryYear: "2030"))
        
        // Invalid expiry year
        XCTAssertThrowsError(try CardValidator.validate(expiryMonth: "12", expiryYear: "1999"))
        XCTAssertThrowsError(try CardValidator.validate(expiryMonth: "12", expiryYear: nil))
        XCTAssertThrowsError(try CardValidator.validate(expiryMonth: "12", expiryYear: "30")) // Two-digit year
        
        // Invalid combinations
        XCTAssertThrowsError(try CardValidator.validate(expiryMonth: nil, expiryYear: nil))
        XCTAssertThrowsError(try CardValidator.validate(expiryMonth: "00", expiryYear: "1999"))
    }
     
    func testValidateCVC() {
        // Valid CVC
        XCTAssertNoThrow(try CardValidator.validate(cvc: "123", requiredLength: 3))
        XCTAssertNoThrow(try CardValidator.validate(cvc: "1234", requiredLength: 4))
        
        // Invalid CVC - wrong length
        XCTAssertThrowsError(try CardValidator.validate(cvc: "12", requiredLength: 3))
        XCTAssertThrowsError(try CardValidator.validate(cvc: "12345", requiredLength: 4))
        
        // Invalid CVC - nil or empty
        XCTAssertThrowsError(try CardValidator.validate(cvc: nil, requiredLength: 3))
        XCTAssertThrowsError(try CardValidator.validate(cvc: "", requiredLength: 3))
        
        // Invalid CVC - non-numeric characters
        XCTAssertThrowsError(try CardValidator.validate(cvc: "12a", requiredLength: 3))
        XCTAssertThrowsError(try CardValidator.validate(cvc: "1 3", requiredLength: 3))
    }

    func testValidateNameOnCard() {
        // Valid name on card
        XCTAssertNoThrow(try CardValidator.validate(nameOnCard: "John Doe"))
        XCTAssertNoThrow(try CardValidator.validate(nameOnCard: "Jane"))

        // Invalid name on card - nil or empty
        XCTAssertThrowsError(try CardValidator.validate(nameOnCard: nil))
        XCTAssertThrowsError(try CardValidator.validate(nameOnCard: ""))
    }
    
    func testValidateCard() {
        let validCard = Card(number: "4111111111111111", expiryMonth: "12", expiryYear: "2030", cvc: "123", name: "John Doe")
        let invalidSchema = Card(number: "34111111111111111", expiryMonth: "12", expiryYear: "2030", cvc: "123", name: "John Doe")
        let invalidCardNumber = Card(number: "4111111122223", expiryMonth: "12", expiryYear: "2030", cvc: "123", name: "John Doe")
        let invalidExpiry = Card(number: "4111111111111111", expiryMonth: "13", expiryYear: "2030", cvc: "123", name: "John Doe")
        let invalidCVC = Card(number: "4111111111111111", expiryMonth: "12", expiryYear: "2030", cvc: "12", name: "John Doe")
        let invalidName = Card(number: "4111111111111111", expiryMonth: "12", expiryYear: "2030", cvc: "123", name: "")
        
        // Valid card
        XCTAssertNoThrow(try CardValidator.validate(
            card: validCard,
            nameRequired: true,
            supportedSchemes: [visaScheme])
        )
        XCTAssertThrowsError(try CardValidator.validate(
            card: invalidSchema,
            nameRequired: true,
            supportedSchemes: [visaScheme])
        )
        
        // Invalid card number
        XCTAssertThrowsError(try CardValidator.validate(
            card: invalidCardNumber,
            nameRequired: true,
            supportedSchemes: [visaScheme])
        )
        
        // Invalid expiry
        XCTAssertThrowsError(try CardValidator.validate(
            card: invalidExpiry,
            nameRequired: true,
            supportedSchemes: [visaScheme])
        )
        
        // Invalid CVC
        XCTAssertThrowsError(try CardValidator.validate(
            card: invalidCVC,
            nameRequired: true,
            supportedSchemes: [visaScheme])
        )
        
        // Invalid name on card
        XCTAssertThrowsError(try CardValidator.validate(
            card: invalidName,
            nameRequired: true,
            supportedSchemes: [visaScheme])
        )
        
        // Valid card without name required
        XCTAssertNoThrow(try CardValidator.validate(
            card: validCard,
            nameRequired: false,
            supportedSchemes: [visaScheme])
        )
        XCTAssertNoThrow(try CardValidator.validate(
            card: invalidName,
            nameRequired: false,
            supportedSchemes: [visaScheme])
        )
    }
    
    func testPossibleBrandTypesForCardNumber() {
        var candidates = CardValidator.possibleBrands(forCardNumber: "6")
        XCTAssertEqual(candidates.count, 3)
        candidates = CardValidator.possibleBrands(forCardNumber: "60")
        XCTAssertEqual(candidates.count, 2)
        XCTAssertEqual(candidates.first, CardBrand.discover)
        candidates = CardValidator.possibleBrands(forCardNumber: nil)
        XCTAssertEqual(candidates.count, 8)
        candidates = CardValidator.possibleBrands(forCardNumber: "")
        XCTAssertEqual(candidates.count, 8)
    }
    
    func testLuhnValidation() {
        // Valid card numbers that pass Luhn validation
        let validCardNumbers = [
            // Visa (16 digits)
            "4111111111111111",
            "4012888888881881",
            "4532015112830366",
            
            // Mastercard (16 digits)
            "5555555555554444",
            "5105105105105100",
            "5436031030606378",
            
            // American Express (15 digits)
            "378282246310005",
            "371449635398431",
            "340000000000009",
            
            // Discover (16 digits)
            "6011111111111117",
            "6011000990139424",
            "6011000000000004",
            
            // JCB (16 digits)
            "3530111333300000",
            "3566002020360505",
            "3530000000000003",
            
            // UnionPay (16 digits)
            "6200000000000005",
            "6212345678901232",
            "6250941006528599",
            
            // Diners Club (14 digits)
            "36227206271667",
            "36700102000000",
            "36148900647913"
        ]
        
        // Invalid card numbers that fail Luhn validation
        let invalidCardNumbers = [
            // Visa with incorrect check digit (16 digits)
            "4111111111111112",
            "4012888888881882",
            "4916994372352807",
            
            // Mastercard with incorrect check digit (16 digits)
            "5555555555554443",
            "5105105105105101",
            "5436031030606379",
            
            // American Express with incorrect check digit (15 digits)
            "378282246310006",
            "371449635398432",
            "340000000000008",
            
            // Discover with incorrect check digit (16 digits)
            "6011111111111110",
            "6011000990139425",
            "6011000000000005",
            
            // JCB with incorrect check digit (16 digits)
            "3530111333300001",
            "3566002020360506",
            "3530000000000004",
            
            // UnionPay with incorrect check digit (16 digits)
            "6200000000000006",
            "6212345678901233",
            "6250941006528590",
            
            // Diners Club with incorrect check digit (14 digits)
            "36227206271668",
            "36700102000001",
            "36148900647914",
            
            // Common test cases
            "4242424242424241"  // Test card with wrong check digit
        ]
        
        // Test valid card numbers
        for cardNumber in validCardNumbers {
            let brand = CardValidator.brand(forCardNumber: cardNumber)
            if !CardBrand.allAvailable.contains(brand) { continue }
            XCTAssertNoThrow(try CardValidator.validate(number: cardNumber, supportedSchemes: [brand]),
                            "Valid card number \(cardNumber) should pass Luhn validation")
        }
        
        // Test invalid card numbers
        for cardNumber in invalidCardNumbers {
            // For this test, we need to ensure the card number is recognized as a valid brand
            // but fails the Luhn check, so we'll use its detected scheme
            let brand = CardValidator.brand(forCardNumber: cardNumber)
            
            // First ensure the card number has valid length and format for the scheme
            if CardValidator.isValidCardLength(cardNumber) {
                XCTAssertThrowsError(try CardValidator.validate(number: cardNumber, supportedSchemes: [brand]),
                                    "Invalid card number \(cardNumber) should fail Luhn validation")
            }
        }
    }

    func testPaymentLocalizationTablesHaveConsistentKeysAndFormats() throws {
        let bundle = Bundle.payment
        let english = try localizationTable(in: bundle, localization: "en")

        for localization in bundle.localizations {
            let table = try localizationTable(in: bundle, localization: localization)
            XCTAssertEqual(Set(table.keys), Set(english.keys), "Localization keys differ for \(localization)")
            for key in english.keys {
                XCTAssertEqual(
                    table[key]?.components(separatedBy: "%@").count,
                    english[key]?.components(separatedBy: "%@").count,
                    "Format placeholders differ for \(key) in \(localization)"
                )
            }
        }
    }

    func testLanguageBundleSupportsRegionalAndScriptVariants() {
        XCTAssertEqual(
            NSLocalizedString(
                "Invalid card number",
                bundle: Bundle.payment.language(.portugueseBrazil),
                comment: ""
            ),
            "Número do cartão inválido"
        )
        XCTAssertEqual(
            NSLocalizedString(
                "Invalid card number",
                bundle: Bundle.payment.language(.chineseTraditional),
                comment: ""
            ),
            "卡號無效"
        )
    }

    private func localizationTable(in bundle: Bundle, localization: String) throws -> [String: String] {
        let localizedBundle = try XCTUnwrap(
            bundle.path(forResource: localization, ofType: "lproj").flatMap(Bundle.init(path:))
        )
        let path = try XCTUnwrap(localizedBundle.path(forResource: "Localizable", ofType: "strings"))
        return try XCTUnwrap(NSDictionary(contentsOfFile: path) as? [String: String])
    }
}
