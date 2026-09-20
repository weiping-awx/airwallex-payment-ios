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
    private var mockProviderDelegate: MockProviderDelegate!
    private var mockSession: Session!
    private var mockCustomerId = "customer_id"
    private var mockClientSecret = "client_secret"
    private var mockIntentId = "intent_id"
    private var mockPaymentIntent: AWXPaymentIntent!
    private var mockApplePayOptions: AWXApplePayOptions!
    
    private var mockMethodType: AWXPaymentMethodType!
    private var mockValidCard: AWXCard!
    private var mockValidBilling: AWXPlaceDetails!

    override func setUpWithError() throws {
        try super.setUpWithError()
        // Put setup code here. This method is called before the invocation of each test method in the class.
        mockPaymentResultDelegate = MockPaymentResultDelegate()
        mockMethodType = AWXPaymentMethodType()
        mockMethodType.name = AWXCardKey
        mockMethodType.cardSchemes = AWXCardScheme.allAvailable
        mockProviderDelegate = MockProviderDelegate()
        
        mockPaymentIntent = AWXPaymentIntent()
        mockPaymentIntent.id = mockIntentId
        mockPaymentIntent.clientSecret = mockClientSecret
        mockPaymentIntent.amount = NSDecimalNumber(string: "99")
        mockPaymentIntent.currency = "AUD"
        mockPaymentIntent.customerId = "mock_customer_id"
        
        mockApplePayOptions = AWXApplePayOptions(merchantIdentifier: "merchant_id")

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
        mockMethodType.name = AWXCardKey
        XCTAssertThrowsError(try ApplePayProvider.validate(paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case ApplePayProvider.ValidationError.invalidMethodType(_) = error else {
                XCTFail("Expected ApplePayProvider.ValidationError.invalidMethodType, but get \(error)")
                return
            }
        }
    }

    func testApplePayProviderInvalidApplePayOptions() {
        mockMethodType.name = AWXApplePayKey
        mockSession.applePayOptions = mockApplePayOptions
        XCTAssertNoThrow(try ApplePayProvider.validate(paymentMethodType: mockMethodType, session: mockSession))

        // nil applePayOptions
        mockSession.applePayOptions = nil
        XCTAssertThrowsError(try ApplePayProvider.validate(paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case ApplePayProvider.ValidationError.invalidApplePayOptions(_) = error else {
                XCTFail("Expected ApplePayProvider.ValidationError.invalidApplePayOptions, but got \(error)")
                return
            }
        }
        
        // applePayOption with invalid merchant identifier
        mockSession.applePayOptions = AWXApplePayOptions(merchantIdentifier: "")
        XCTAssertThrowsError(try ApplePayProvider.validate(paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case ApplePayProvider.ValidationError.invalidApplePayOptions(_) = error else {
                XCTFail("Expected ApplePayProvider.ValidationError.invalidApplePayOptions, but got \(error)")
                return
            }
        }
        
        // invalid payment network
        mockSession.applePayOptions = mockApplePayOptions
        mockApplePayOptions.supportedNetworks = [.cartesBancaires]
        XCTAssertThrowsError(try ApplePayProvider.validate(paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case ApplePayProvider.ValidationError.invalidApplePayOptions(_) = error else {
                XCTFail("Expected ApplePayProvider.ValidationError.invalidApplePayOptions, but got \(error)")
                return
            }
        }
    }
    
    func testCardProviderValidateWithCard() {
        mockMethodType.name = AWXCardKey
        
        // Test valid card and billing
        XCTAssertNoThrow(try CardProvider.validate(card: mockValidCard, billing: mockValidBilling, paymentMethodType: mockMethodType, session: mockSession))
        
        // Test invalid method type
        mockMethodType.name = AWXApplePayKey
        XCTAssertThrowsError(try CardProvider.validate(card: mockValidCard, billing: mockValidBilling, paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case CardProvider.ValidationError.invalidMethodType(_) = error else {
                XCTFail("Expected CardProvider.ValidationError.invalidMethodType, but got \(error)")
                return
            }
        }
    }
    
    func testCardProviderValidationWithInvalidCardNubmer() {
        // Test invalid card number
        mockValidCard.number = "123"
        XCTAssertThrowsError(try CardProvider.validate(card: mockValidCard, billing: mockValidBilling, paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case CardProvider.ValidationError.invalidCardInfo(_) = error else {
                XCTFail("Expected CardProvider.ValidationError.invalidCardInfo, but got \(error)")
                return
            }
        }
    }
    
    func testCardProviderValidationWithInvalidCVC() {
        // Test invalid card cvc
        mockValidCard.cvc = "1111"
        XCTAssertThrowsError(try CardProvider.validate(card: mockValidCard, billing: mockValidBilling, paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case CardProvider.ValidationError.invalidCardInfo(_) = error else {
                XCTFail("Expected CardProvider.ValidationError.invalidCardInfo, but got \(error)")
                return
            }
        }
    }
    func testCardProviderValidationWithInvalidExpiry() {
        // Test invalid card expiry
        mockValidCard.expiryMonth = "13"
        XCTAssertThrowsError(try CardProvider.validate(card: mockValidCard, billing: mockValidBilling, paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case CardProvider.ValidationError.invalidCardInfo(_) = error else {
                XCTFail("Expected CardProvider.ValidationError.invalidCardInfo, but got \(error)")
                return
            }
        }
        
        mockValidCard.expiryMonth = "0"
        XCTAssertThrowsError(try CardProvider.validate(card: mockValidCard, billing: mockValidBilling, paymentMethodType: mockMethodType, session: mockSession)) { error in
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
        XCTAssertThrowsError(try CardProvider.validate(card: mockValidCard, billing: mockValidBilling, paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case CardProvider.ValidationError.invalidCardInfo(_) = error else {
                XCTFail("Expected CardProvider.ValidationError.invalidCardInfo, but got \(error)")
                return
            }
        }
    }
    
    func testEmptyCardHolderName() {
        // Test invalid card holder name
        mockSession.requiredBillingContactFields = [.name]
        mockValidCard.name = ""
        XCTAssertThrowsError(try CardProvider.validate(card: mockValidCard, billing: mockValidBilling, paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case CardProvider.ValidationError.invalidCardInfo(_) = error else {
                XCTFail("Expected CardProvider.ValidationError.invalidCardInfo, but got \(error)")
                return
            }
        }
    }
    
    func testCardProviderValidateWithBilling() {
        mockMethodType.name = AWXCardKey
        mockSession.requiredBillingContactFields = [.name, .email, .phone, .countryCode]

        // Test valid card and billing
        XCTAssertNoThrow(try CardProvider.validate(card: mockValidCard, billing: mockValidBilling, paymentMethodType: mockMethodType, session: mockSession))
        
        // Test missing billing info
        XCTAssertThrowsError(try CardProvider.validate(card: mockValidCard, billing: nil, paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case CardProvider.ValidationError.invalidBillingInfo(_) = error else {
                XCTFail("Expected CardProvider.ValidationError.invalidBillingInfo, but got \(error)")
                return
            }
        }
        
        // Test invalid billing name
        let invalidBillingName = mockValidBilling.copy() as! AWXPlaceDetails
        invalidBillingName.firstName = ""
        XCTAssertThrowsError(try CardProvider.validate(card: mockValidCard, billing: invalidBillingName, paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case CardProvider.ValidationError.invalidBillingInfo(_) = error else {
                XCTFail("Expected CardProvider.ValidationError.invalidBillingInfo, but got \(error)")
                return
            }
        }
        
        // Test invalid billing email
        let invalidBillingEmail = mockValidBilling.copy() as! AWXPlaceDetails
        for invalidEmail in ["invalid-email", nil, ""] {
            invalidBillingEmail.email = invalidEmail
            XCTAssertThrowsError(try CardProvider.validate(card: mockValidCard, billing: invalidBillingEmail, paymentMethodType: mockMethodType, session: mockSession)) { error in
                guard case CardProvider.ValidationError.invalidBillingInfo(_) = error else {
                    XCTFail("Expected CardProvider.ValidationError.invalidBillingInfo, but got \(error)")
                    return
                }
            }
        }
        
        // Test invalid country code
        let invalidBillingCountryCode = mockValidBilling.copy() as! AWXPlaceDetails
        for invalidCountryCode in ["XXX", nil, ""] {
            invalidBillingCountryCode.address?.countryCode = invalidCountryCode
            XCTAssertThrowsError(try CardProvider.validate(card: mockValidCard, billing: invalidBillingCountryCode, paymentMethodType: mockMethodType, session: mockSession)) { error in
                guard case CardProvider.ValidationError.invalidBillingInfo(_) = error else {
                    XCTFail("Expected CardProvider.ValidationError.invalidBillingInfo, but got \(error)")
                    return
                }
            }
        }
    }

    func testCardProviderValidateWithInvalidAddress() {
        mockMethodType.name = AWXCardKey
        mockSession.requiredBillingContactFields = [.address]
        XCTAssertNoThrow(try CardProvider.validate(card: mockValidCard, billing: mockValidBilling, paymentMethodType: mockMethodType, session: mockSession))
        
        // Test missing address
        let invalidAddressNil = mockValidBilling.copy() as! AWXPlaceDetails
        invalidAddressNil.address = nil
        XCTAssertThrowsError(try CardProvider.validate(card: mockValidCard, billing: invalidAddressNil, paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case CardProvider.ValidationError.invalidBillingInfo(_) = error else {
                XCTFail("Expected CardProvider.ValidationError.invalidBillingInfo, but got \(error)")
                return
            }
        }
        
        // Test invalid country code
        let invalidAddressCountryCode = mockValidBilling.copy() as! AWXPlaceDetails
        for countryCode in ["XXX", nil, ""] {
            invalidAddressCountryCode.address?.countryCode = countryCode
            XCTAssertThrowsError(try CardProvider.validate(card: mockValidCard, billing: invalidAddressCountryCode, paymentMethodType: mockMethodType, session: mockSession)) { error in
                guard case CardProvider.ValidationError.invalidBillingInfo(_) = error else {
                    XCTFail("Expected CardProvider.ValidationError.invalidBillingInfo, but got \(error)")
                    return
                }
            }
        }
        
        // Test invalid state
        let invalidAddressState = mockValidBilling.copy() as! AWXPlaceDetails
        for string in ["", nil] {
            invalidAddressState.address?.state = string
            XCTAssertThrowsError(try CardProvider.validate(card: mockValidCard, billing: invalidAddressState, paymentMethodType: mockMethodType, session: mockSession)) { error in
                guard case CardProvider.ValidationError.invalidBillingInfo(_) = error else {
                    XCTFail("Expected CardProvider.ValidationError.invalidBillingInfo, but got \(error)")
                    return
                }
            }
        }
        
        // Test invalid city
        let invalidAddressCity = mockValidBilling.copy() as! AWXPlaceDetails
        for string in ["", nil] {
            invalidAddressCity.address?.city = string
            XCTAssertThrowsError(try CardProvider.validate(card: mockValidCard, billing: invalidAddressCity, paymentMethodType: mockMethodType, session: mockSession)) { error in
                guard case CardProvider.ValidationError.invalidBillingInfo(_) = error else {
                    XCTFail("Expected CardProvider.ValidationError.invalidBillingInfo, but got \(error)")
                    return
                }
            }
        }
        
        // Test invalid street
        let invalidAddressStreet = mockValidBilling.copy() as! AWXPlaceDetails
        for string in ["", nil] {
            invalidAddressStreet.address?.street = string
            XCTAssertThrowsError(try CardProvider.validate(card: mockValidCard, billing: invalidAddressStreet, paymentMethodType: mockMethodType, session: mockSession)) { error in
                guard case CardProvider.ValidationError.invalidBillingInfo(_) = error else {
                    XCTFail("Expected CardProvider.ValidationError.invalidBillingInfo, but got \(error)")
                    return
                }
            }
        }
        
        // Test invalid postcode
        let invalidAddressPostcode = mockValidBilling.copy() as! AWXPlaceDetails
        for string in ["", nil] {
            invalidAddressPostcode.address?.postcode = string
            XCTAssertThrowsError(try CardProvider.validate(card: mockValidCard, billing: invalidAddressPostcode, paymentMethodType: mockMethodType, session: mockSession)) { error in
                guard case CardProvider.ValidationError.invalidBillingInfo(_) = error else {
                    XCTFail("Expected CardProvider.ValidationError.invalidBillingInfo, but got \(error)")
                    return
                }
            }
        }
    }

    func testCardProviderValidate_RuleDrivenAddress_HK_NoPostcodeRequired() {
        // HK's `fmt` doesn't include %Z, so the validator should accept a missing postcode.
        // AWXPlaceDetails.address is @property(copy), so we mutate via `hk.address?.*` to act
        // on the stored copy, not the local that was passed to the setter.
        mockMethodType.name = AWXCardKey
        mockSession.requiredBillingContactFields = [.address]
        let hk = AWXPlaceDetails()
        let address = AWXAddress()
        address.countryCode = "HK"
        address.state = "Kowloon"
        address.city = "Tsim Sha Tsui"
        address.street = "1 Salisbury Rd"
        hk.address = address
        XCTAssertNoThrow(try CardProvider.validate(card: mockValidCard, billing: hk, paymentMethodType: mockMethodType, session: mockSession),
                         "HK has no postcode in fmt — missing postcode is fine")

        // City IS in HK's fmt — clear it and expect a city-required error.
        hk.address?.city = ""
        XCTAssertThrowsError(try CardProvider.validate(card: mockValidCard, billing: hk, paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case CardProvider.ValidationError.invalidBillingInfo = error else {
                XCTFail("Expected invalidBillingInfo, got \(error)")
                return
            }
        }
    }

    func testCardProviderValidate_RuleDrivenAddress_GB_NoStateRequired() {
        // GB's `fmt` doesn't include %S — no state required.
        mockMethodType.name = AWXCardKey
        mockSession.requiredBillingContactFields = [.address]
        let gb = AWXPlaceDetails()
        let address = AWXAddress()
        address.countryCode = "GB"
        address.city = "London"
        address.street = "10 Downing Street"
        address.postcode = "SW1A 2AA"
        gb.address = address
        XCTAssertNoThrow(try CardProvider.validate(card: mockValidCard, billing: gb, paymentMethodType: mockMethodType, session: mockSession),
                         "GB has no state in fmt — state can be empty")

        // Postcode IS in GB's fmt — clear it and expect a postcode-required error.
        gb.address?.postcode = ""
        XCTAssertThrowsError(try CardProvider.validate(card: mockValidCard, billing: gb, paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case CardProvider.ValidationError.invalidBillingInfo = error else {
                XCTFail("Expected invalidBillingInfo, got \(error)")
                return
            }
        }
    }

    func testCardProviderValidate_RuleDrivenAddress_AE_OnlyStateRequired() {
        // AE's `fmt` is `%N%n%O%n%A%n%S` → only street + state are required.
        mockMethodType.name = AWXCardKey
        mockSession.requiredBillingContactFields = [.address]
        let ae = AWXPlaceDetails()
        let address = AWXAddress()
        address.countryCode = "AE"
        address.street = "1 Sheikh Zayed Rd"
        address.state = "Dubai"
        ae.address = address
        XCTAssertNoThrow(try CardProvider.validate(card: mockValidCard, billing: ae, paymentMethodType: mockMethodType, session: mockSession),
                         "AE rule has only %A and %S — city/postcode aren't required")
    }

    func testCardProviderValidateWithValidConsent() {
        mockMethodType.name = AWXCardKey
        
        // Test valid consent for one-off session (no consent options)
        let validConsent = AWXPaymentConsent()
        validConsent.id = "cst_validConsentId"
        XCTAssertNoThrow(try CardProvider.validate(consent: validConsent, paymentMethodType: mockMethodType, session: mockSession))
    }
    
    func testCardProviderValidateConsentWithInvalidMethodType() {
        let validConsent = AWXPaymentConsent()
        validConsent.id = "cst_validConsentId"
        
        // Test invalid method type
        mockMethodType.name = AWXApplePayKey
        
        XCTAssertThrowsError(try CardProvider.validate(consent: validConsent, paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case CardProvider.ValidationError.invalidMethodType(_) = error else {
                XCTFail("Expected CardProvider.ValidationError.invalidMethodType, but got \(error)")
                return
            }
        }
    }
    
    func testCardProviderValidateConsentWithEmptyId() {
        mockMethodType.name = AWXCardKey
        
        // Test empty consent ID
        let invalidConsent = AWXPaymentConsent()
        invalidConsent.id = ""
        XCTAssertThrowsError(try CardProvider.validate(consent: invalidConsent, paymentMethodType: mockMethodType, session: mockSession)) { error in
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
            paymentConsentOptions: PaymentConsentOptions(nextTriggeredBy: .merchantType),
            returnURL: "https://example.com"
        )
        
        mockMethodType.name = AWXCardKey
        
        // Test consent without payment method ID (should fail for recurring)
        let consentWithoutMethodId = AWXPaymentConsent()
        consentWithoutMethodId.id = "cst_validConsentId"
        consentWithoutMethodId.paymentMethod = AWXPaymentMethod()
        // paymentMethod.id is nil
        
        XCTAssertThrowsError(try CardProvider.validate(consent: consentWithoutMethodId, paymentMethodType: mockMethodType, session: sessionWithConsent)) { error in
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
        
        XCTAssertNoThrow(try CardProvider.validate(consent: consentWithMethodId, paymentMethodType: mockMethodType, session: sessionWithConsent))
    }
    
    func testCardProviderValidateConsentIdClassMethod() {
        mockMethodType.name = AWXCardKey
        
        // Test valid consent ID with one-off session
        XCTAssertNoThrow(try CardProvider.validate(consentId: "cst_validConsentId", paymentMethodType: mockMethodType, session: mockSession))
        
        // Test empty consent ID
        XCTAssertThrowsError(try CardProvider.validate(consentId: "", paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case CardProvider.ValidationError.invalidConsent(_) = error else {
                XCTFail("Expected CardProvider.ValidationError.invalidConsent, but got \(error)")
                return
            }
        }
        
        // Test invalid method type
        mockMethodType.name = AWXApplePayKey
        XCTAssertThrowsError(try CardProvider.validate(consentId: "cst_validConsentId", paymentMethodType: mockMethodType, session: mockSession)) { error in
            guard case CardProvider.ValidationError.invalidMethodType(_) = error else {
                XCTFail("Expected CardProvider.ValidationError.invalidMethodType, but got \(error)")
                return
            }
        }
        
        // Reset method type
        mockMethodType.name = AWXCardKey
        
        // Test with recurring session (should fail because consent ID is only for one-off)
        let recurringSession = TestSessionFactory.recurringSession(
            amount: NSDecimalNumber(string: "99"),
            nextTriggeredBy: .merchantType
        )
        
        XCTAssertThrowsError(try CardProvider.validate(consentId: "cst_validConsentId", paymentMethodType: mockMethodType, session: recurringSession)) { error in
            // Should throw an error because consent payment with ID is only for one-off transactions
            XCTAssertTrue(error.localizedDescription.contains("transaction mode should be one-off"))
        }
        
        // Test with nil payment method type (low-level API integration)
        XCTAssertNoThrow(try CardProvider.validate(consentId: "cst_validConsentId", paymentMethodType: nil, session: mockSession))
    }

    // MARK: - Additional tests for ApplePayProvider.validate()
    
    func testApplePayValidateHappyPath() {
        // Setup Apple Pay method type
        mockMethodType.name = AWXApplePayKey
        mockMethodType.displayName = "Apple Pay"
        mockSession.applePayOptions = mockApplePayOptions
        mockApplePayOptions.supportedNetworks = [.visa, .masterCard]
        
        // Validation should pass with correct setup
        XCTAssertNoThrow(try ApplePayProvider.validate(paymentMethodType: mockMethodType, session: mockSession))
    }
    
    func testApplePayValidateCITNotSupported() {
        // Setup Apple Pay method type
        mockMethodType.name = AWXApplePayKey
        mockMethodType.displayName = "Apple Pay"
        mockMethodType.transactionMode = AWXPaymentTransactionModeRecurring
        
        let recurringSession = TestSessionFactory.recurringSession(
            amount: 100,
            nextTriggeredBy: .customerType
        )
        recurringSession.applePayOptions = mockApplePayOptions
        recurringSession.applePayOptions?.supportedNetworks = [.visa, .masterCard]
        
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
        mockMethodType.name = AWXApplePayKey
        mockMethodType.displayName = "Apple Pay"
        mockMethodType.transactionMode = AWXPaymentTransactionModeRecurring
        
        mockPaymentIntent.customerId = "mock_customer_id"
        // Create Session with recurring options and CIT
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            applePayOptions: mockApplePayOptions,
            paymentConsentOptions: PaymentConsentOptions(nextTriggeredBy: .customerType), // CIT
            returnURL: "https://example.com/return"
        )
        session.applePayOptions?.supportedNetworks = [.visa, .masterCard]
        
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
