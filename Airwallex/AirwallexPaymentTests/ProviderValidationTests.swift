//
//  ProviderValidationTests.swift
//  PaymentTests
//
//  Created by Weiping Li on 2025/3/26.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexPayment
import UIKit
import XCTest

class ProviderValidationTests: XCTestCase {
    
    private var mockPaymentResultDelegate: MockPaymentResultDelegate!
    private var mockSession: Session!
    private var mockCustomerId = "customer_id"
    private var mockClientSecret = "client_secret"
    private var mockIntentId = "intent_id"
    private var mockPaymentIntent: AWXPaymentIntent!
    private var mockApplePayOptions: ApplePayOptions!
    
    private var mockMethodType: AWXPaymentMethodType!
    private var mockValidCard: AWXCard!
    private var mockValidBilling: AWXPlaceDetails!

    override func setUpWithError() throws {
        try super.setUpWithError()
        // Put setup code here. This method is called before the invocation of each test method in the class.
        mockPaymentResultDelegate = MockPaymentResultDelegate()
        mockMethodType = AWXPaymentMethodType()
        mockMethodType.name = PaymentMethodKeys.card
        mockMethodType.cardSchemes = AWXCardScheme.allAvailable
        
        mockPaymentIntent = AWXPaymentIntent()
        mockPaymentIntent.id = mockIntentId
        mockPaymentIntent.clientSecret = mockClientSecret
        mockPaymentIntent.amount = NSDecimalNumber(string: "99")
        mockPaymentIntent.currency = "AUD"
        mockPaymentIntent.customerId = "mock_customer_id"
        
        mockApplePayOptions = ApplePayOptions(merchantIdentifier: "merchant_id")

        mockSession = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            applePayOptions: mockApplePayOptions
        )
        
        mockValidCard = AWXCard(
            name: "John Doe",
            cardNumber: "4111111111111111",
            expiryMonth: "12",
            expiryYear: "2030",
            cvc: "123"
        )
        let billing = AWXPlaceDetails()
        let address = AWXAddress()
        address.street = "street"
        address.city = "city"
        address.state = "state"
        address.countryCode = "AU"
        address.postcode = "1234"
        billing.address = address
        billing.firstName = "John"
        billing.lastName = "Doe"
        billing.email = "test@test.com"
        billing.phoneNumber = "+1234567890"
        mockValidBilling = billing
    }
    
    func testApplePayProviderInvalidMethodType() {
        mockMethodType.name = PaymentMethodKeys.card
        XCTAssertThrowsError(try ApplePayProvider.validate(paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case ApplePayProvider.ValidationError.invalidMethodType(_) = error else {
                XCTFail("Expected ApplePayProvider.ValidationError.invalidMethodType, but get \(error)")
                return
            }
        }
    }

    func testApplePayProviderInvalidApplePayOptions() {
        mockMethodType.name = PaymentMethodKeys.applePay
        XCTAssertNoThrow(try ApplePayProvider.validate(paymentMethodType: mockMethodType, session: mockSession))

        let sessionWithoutOptions = Session(paymentIntent: mockPaymentIntent, countryCode: "AU")
        XCTAssertThrowsError(try ApplePayProvider.validate(paymentMethodType: mockMethodType, session: sessionWithoutOptions)) { error in
            guard case ApplePayProvider.ValidationError.invalidApplePayOptions(_) = error else {
                XCTFail("Expected ApplePayProvider.ValidationError.invalidApplePayOptions, but got \(error)")
                return
            }
        }

        let invalidMerchantSession = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            applePayOptions: ApplePayOptions(merchantIdentifier: "")
        )
        XCTAssertThrowsError(try ApplePayProvider.validate(paymentMethodType: mockMethodType, session: invalidMerchantSession)) { error in
            guard case ApplePayProvider.ValidationError.invalidApplePayOptions(_) = error else {
                XCTFail("Expected ApplePayProvider.ValidationError.invalidApplePayOptions, but got \(error)")
                return
            }
        }

        mockApplePayOptions.supportedNetworks = [.cartesBancaires]
        mockSession = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            applePayOptions: mockApplePayOptions
        )
        XCTAssertThrowsError(try ApplePayProvider.validate(paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case ApplePayProvider.ValidationError.invalidApplePayOptions(_) = error else {
                XCTFail("Expected ApplePayProvider.ValidationError.invalidApplePayOptions, but got \(error)")
                return
            }
        }
    }
    
    func testCardProviderValidateWithCard() {
        mockMethodType.name = PaymentMethodKeys.card

        XCTAssertNoThrow(try CardProvider.validate(card: mockValidCard, session: mockSession))
    }

    func testCardProviderValidateMethodTypeAndSession() {
        mockMethodType.name = PaymentMethodKeys.applePay
        XCTAssertThrowsError(try CardProvider.validateMethodTypeAndSession(paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case CardProvider.ValidationError.invalidMethodType(_) = error else {
                XCTFail("Expected CardProvider.ValidationError.invalidMethodType, but got \(error)")
                return
            }
        }

        mockMethodType.name = PaymentMethodKeys.card
        mockMethodType.cardSchemes = []
        XCTAssertThrowsError(try CardProvider.validateMethodTypeAndSession(paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case CardProvider.ValidationError.invalidCardSchemes(_) = error else {
                XCTFail("Expected CardProvider.ValidationError.invalidCardSchemes, but got \(error)")
                return
            }
        }

        mockMethodType.cardSchemes = [AWXCardScheme(name: "unknown")]
        XCTAssertThrowsError(try CardProvider.validateMethodTypeAndSession(paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case CardProvider.ValidationError.invalidCardSchemes(_) = error else {
                XCTFail("Expected CardProvider.ValidationError.invalidCardSchemes, but got \(error)")
                return
            }
        }
    }
    
    func testCardProviderValidationWithInvalidCardNubmer() {
        // Test invalid card number
        mockValidCard.number = "123"
        XCTAssertThrowsError(try CardProvider.validate(card: mockValidCard, session: mockSession)) { error in
            guard case CardProvider.ValidationError.invalidCardInfo(_) = error else {
                XCTFail("Expected CardProvider.ValidationError.invalidCardInfo, but got \(error)")
                return
            }
        }
    }
    
    func testCardProviderValidationWithInvalidCVC() {
        // Test invalid card cvc
        mockValidCard.cvc = "1111"
        XCTAssertThrowsError(try CardProvider.validate(card: mockValidCard, session: mockSession)) { error in
            guard case CardProvider.ValidationError.invalidCardInfo(_) = error else {
                XCTFail("Expected CardProvider.ValidationError.invalidCardInfo, but got \(error)")
                return
            }
        }
    }
    func testCardProviderValidationWithInvalidExpiry() {
        // Test invalid card expiry
        mockValidCard.expiryMonth = "13"
        XCTAssertThrowsError(try CardProvider.validate(card: mockValidCard, session: mockSession)) { error in
            guard case CardProvider.ValidationError.invalidCardInfo(_) = error else {
                XCTFail("Expected CardProvider.ValidationError.invalidCardInfo, but got \(error)")
                return
            }
        }
        
        mockValidCard.expiryMonth = "0"
        XCTAssertThrowsError(try CardProvider.validate(card: mockValidCard, session: mockSession)) { error in
            guard case CardProvider.ValidationError.invalidCardInfo(_) = error else {
                XCTFail("Expected CardProvider.ValidationError.invalidCardInfo, but got \(error)")
                return
            }
        }
        
        let components = Calendar.current.dateComponents(
            Set([Calendar.Component.month, Calendar.Component.year]),
            from: Date()
        )
        var month = (components.month ?? 0)
        var year = components.year ?? 25
        if month == 0 {
            month = 12
            year -= 1
        } else {
            month -= 1
        }
        mockValidCard.expiryMonth = "\(month)"
        mockValidCard.expiryYear = "\(year)"
        XCTAssertThrowsError(try CardProvider.validate(card: mockValidCard, session: mockSession)) { error in
            guard case CardProvider.ValidationError.invalidCardInfo(_) = error else {
                XCTFail("Expected CardProvider.ValidationError.invalidCardInfo, but got \(error)")
                return
            }
        }
    }
    
    func testCardProviderValidateWithValidConsent() {
        mockMethodType.name = PaymentMethodKeys.card
        
        // Test valid consent for one-off session (no consent options)
        let validConsent = AWXPaymentConsent()
        validConsent.id = "cst_validConsentId"
        XCTAssertNoThrow(try CardProvider.validate(consent: validConsent, session: mockSession))
    }
    
    func testCardProviderValidateConsentWithEmptyId() {
        mockMethodType.name = PaymentMethodKeys.card
        
        // Test empty consent ID
        let invalidConsent = AWXPaymentConsent()
        invalidConsent.id = ""
        XCTAssertThrowsError(try CardProvider.validate(consent: invalidConsent, session: mockSession)) { error in
            guard case CardProvider.ValidationError.invalidConsent(_) = error else {
                XCTFail("Expected CardProvider.ValidationError.invalidConsent, but got \(error)")
                return
            }
        }
    }
    
    func testCardProviderValidateConsentWithRecurringSession() {
        // Test with Session that has payment consent options (recurring scenario)
        let sessionWithConsent = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            paymentConsentOptions: PaymentConsentOptions(nextTriggeredBy: .merchant),
            returnURL: "https://example.com"
        )
        
        mockMethodType.name = PaymentMethodKeys.card
        
        // Test consent without payment method ID (should fail for recurring)
        let consentWithoutMethodId = AWXPaymentConsent()
        consentWithoutMethodId.id = "cst_validConsentId"
        consentWithoutMethodId.paymentMethod = AWXPaymentMethod()
        // paymentMethod.id is nil
        
        XCTAssertThrowsError(try CardProvider.validate(consent: consentWithoutMethodId, session: sessionWithConsent)) { error in
            guard case CardProvider.ValidationError.invalidConsent(let message) = error else {
                XCTFail("Expected CardProvider.ValidationError.invalidConsent, but got \(error)")
                return
            }
            XCTAssertTrue(message.contains("method id required"))
        }
        
        // Test consent with payment method ID (should pass)
        let consentWithMethodId = AWXPaymentConsent()
        consentWithMethodId.id = "cst_validConsentId"
        consentWithMethodId.paymentMethod = AWXPaymentMethod()
        consentWithMethodId.paymentMethod?.id = "pm_validMethodId"
        
        XCTAssertNoThrow(try CardProvider.validate(consent: consentWithMethodId, session: sessionWithConsent))
    }
    
    func testCardProviderValidateConsentIdClassMethod() {
        mockMethodType.name = PaymentMethodKeys.card
        
        // Test valid consent ID with one-off session
        XCTAssertNoThrow(try CardProvider.validate(consentId: "cst_validConsentId", session: mockSession))
        
        // Test empty consent ID
        XCTAssertThrowsError(try CardProvider.validate(consentId: "", session: mockSession)) { error in
            guard case CardProvider.ValidationError.invalidConsent(_) = error else {
                XCTFail("Expected CardProvider.ValidationError.invalidConsent, but got \(error)")
                return
            }
        }

        // Test with recurring session (should fail because consent ID is only for one-off)
        let recurringSession = TestSessionFactory.recurringSession(
            amount: NSDecimalNumber(string: "99"),
            nextTriggeredBy: .merchant
        )
        
        XCTAssertThrowsError(try CardProvider.validate(consentId: "cst_validConsentId", session: recurringSession)) { error in
            // Should throw an error because consent payment with ID is only for one-off transactions
            XCTAssertTrue(error.localizedDescription.contains("transaction mode should be one-off"))
        }
    }

    // MARK: - Additional tests for ApplePayProvider.validate()
    
    func testApplePayValidateHappyPath() {
        // Setup Apple Pay method type
        mockMethodType.name = PaymentMethodKeys.applePay
        mockMethodType.displayName = "Apple Pay"
        mockApplePayOptions.supportedNetworks = [.visa, .masterCard]
        mockSession = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            applePayOptions: mockApplePayOptions
        )

        // Validation should pass with correct setup
        XCTAssertNoThrow(try ApplePayProvider.validate(paymentMethodType: mockMethodType, session: mockSession))
    }
    
    func testApplePayValidateCITNotSupported() {
        // Setup Apple Pay method type
        mockMethodType.name = PaymentMethodKeys.applePay
        mockMethodType.displayName = "Apple Pay"
        mockMethodType.transactionMode = TransactionMode.recurring
        
        mockApplePayOptions.supportedNetworks = [.visa, .masterCard]
        let recurringSession = TestSessionFactory.recurringSession(
            amount: 100,
            applePayOptions: mockApplePayOptions,
            nextTriggeredBy: .customer
        )
        
        XCTAssertThrowsError(try ApplePayProvider.validate(paymentMethodType: mockMethodType, session: recurringSession)) { error in
            guard case ApplePayProvider.ValidationError.applePayNotSupported(let message) = error else {
                XCTFail("Expected ApplePayProvider.ValidationError.applePayNotSupported, but got \(error)")
                return
            }
            XCTAssertEqual(message, "CIT not supported by Apple Pay")
        }
    }
    
    func testApplePayValidateWithSessionTypeConversion() {
        // Setup Apple Pay method type
        mockMethodType.name = PaymentMethodKeys.applePay
        mockMethodType.displayName = "Apple Pay"
        mockMethodType.transactionMode = TransactionMode.recurring
        
        mockPaymentIntent.customerId = "mock_customer_id"
        mockApplePayOptions.supportedNetworks = [.visa, .masterCard]
        // Create Session with recurring options and CIT
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            applePayOptions: mockApplePayOptions,
            paymentConsentOptions: PaymentConsentOptions(nextTriggeredBy: .customer), // CIT
            returnURL: "https://example.com/return"
        )
        
        // Validation should throw "CIT not supported by Apple Pay" error
        XCTAssertThrowsError(try ApplePayProvider.validate(paymentMethodType: mockMethodType, session: session)) { error in
            guard case ApplePayProvider.ValidationError.applePayNotSupported(let message) = error else {
                XCTFail("Expected ApplePayProvider.ValidationError.applePayNotSupported, but got \(error)")
                return
            }
            XCTAssertEqual(message, "CIT not supported by Apple Pay")
        }
    }
}
