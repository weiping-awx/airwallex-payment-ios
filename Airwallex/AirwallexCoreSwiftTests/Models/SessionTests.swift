
//
//  SessionTests.swift
//  AirwallexPaymentTests
//
//  Created by Weiping Li on 2025/8/29.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexCoreSwift
import XCTest

final class SessionTests: XCTestCase {
    
    private var mockPaymentIntent: AWXPaymentIntent!
    private var mockCustomerId = "customer_id"
    private var mockClientSecret = "client_secret"
    private var mockIntentId = "intent_id"
    private var mockCountryCode = "AU"
    private var mockReturnURL = "https://airwallex.com/return"
    override func setUpWithError() throws {
        try super.setUpWithError()
        
        // Create a mock payment intent
        mockPaymentIntent = AWXPaymentIntent()
        mockPaymentIntent.customerId = mockCustomerId
        mockPaymentIntent.clientSecret = mockClientSecret
        mockPaymentIntent.id = mockIntentId
        mockPaymentIntent.amount = NSDecimalNumber(value: 100)
        mockPaymentIntent.currency = "AUD"
    }
    
    // MARK: - Initialization Tests
    
    func testInit_withDefaultParameters() {
        // Test initializing with default parameters
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: mockCountryCode,
            returnURL: mockReturnURL
        )
        
        // Verify properties set from initializer
        XCTAssertEqual(session.paymentIntent, mockPaymentIntent)
        XCTAssertNil(session.paymentConsentOptions)
        XCTAssertTrue(session.autoCapture)
        XCTAssertEqual(session.countryCode, mockCountryCode)
        XCTAssertEqual(session.returnURL, mockReturnURL)
        XCTAssertNil(session.lang)
        XCTAssertNil(session.billing)
        XCTAssertNil(session.applePayOptions)
        XCTAssertFalse(session.isCheckoutSession)
    }

    func testInit_countryCodeDefaultsToCurrentLocale() {
        let session = Session(paymentIntent: mockPaymentIntent)
        XCTAssertEqual(session.countryCode, Session.currentCountryCode)
    }
    
    func testInit_withCheckoutResponse() {
        let response = makeCheckoutResponse(
            mode: .payment,
            locale: "zh-Hans",
            amount: Decimal(string: "12.50"),
            currency: "AUD",
            ipCountryCode: "CN",
            clientSecret: "pa-secret",
            customerId: "cus_1",
            uiOptions: RequestCheckoutResponse.UIOptions(locale: "en"),
            configuration: RequestCheckoutResponse.Configuration(
                paymentMethodOptions: PaymentMethodOptions(autoCapture: false)
            ),
            customer: ContactInfo(
                name: "Jane Doe",
                email: "jane@example.com",
                phoneNumber: "+61 400",
                address: Address(
                    countryCode: "au",
                    state: "NSW",
                    city: "Sydney",
                    street: "1 George St",
                    postcode: "2000"
                )
            )
        )
        let session = makeCheckoutSession(response: response)

        XCTAssertEqual(session.checkoutToken, "checkout-token")
        XCTAssertEqual(session.checkoutSession, response)
        XCTAssertTrue(session.isCheckoutSession)
        XCTAssertNil(session.paymentIntent)
        XCTAssertNil(session.paymentIntentProvider)
        XCTAssertNil(session.paymentConsentOptions)
        XCTAssertEqual(session.transactionMode, TransactionMode.oneOff)
        XCTAssertFalse(session.autoCapture)
        XCTAssertEqual(session.countryCode, "AU")
        XCTAssertEqual(session.lang, "zh-Hans")
        XCTAssertEqual(session.currency, "AUD")
        XCTAssertEqual(session.amount, Decimal(string: "12.50"))
        XCTAssertEqual(session.customerId, "cus_1")
        XCTAssertEqual(session.clientSecret, "pa-secret")
        XCTAssertNil(session.applePayOptions)
        XCTAssertNil(session.returnURL)
        XCTAssertEqual(session.billing?.firstName, "Jane")
        XCTAssertEqual(session.billing?.lastName, "Doe")
        XCTAssertEqual(session.billing?.email, "jane@example.com")
        XCTAssertEqual(session.billing?.phoneNumber, "+61 400")
        XCTAssertEqual(session.billing?.address?.countryCode, "au")
        XCTAssertEqual(session.billing?.address?.city, "Sydney")
    }

    func testCheckoutCountryUsesShopperCountry() {
        let session = makeCheckoutSession(response: makeCheckoutResponse(ipCountryCode: "CN"))
        XCTAssertEqual(session.countryCode, "CN")
    }

    func testCheckoutCountryKeepsInitialValueWhenShopperCountryIsMissing() {
        let session = makeCheckoutSession(response: makeCheckoutResponse(ipCountryCode: "XX"))
        XCTAssertEqual(session.countryCode, Session.currentCountryCode)
    }

    func testInit_checkoutSubscriptionUsesMerchantTrigger() {
        let response = makeCheckoutResponse(
            mode: .subscription,
            currency: "AUD",
            configuration: RequestCheckoutResponse.Configuration(
                paymentOptions: RequestCheckoutResponse.PaymentOptions(
                    paymentMethodSave: RequestCheckoutResponse.PaymentMethodSave(nextTriggeredBy: .merchant)
                )
            )
        )
        let session = makeCheckoutSession(response: response)
        XCTAssertEqual(session.transactionMode, TransactionMode.recurring)
        XCTAssertEqual(session.paymentConsentOptions?.nextTriggeredBy, .merchant)
    }

    func testInit_checkoutSetupDefaultsToCustomerTrigger() {
        let session = makeCheckoutSession(response: makeCheckoutResponse(mode: .setup))
        XCTAssertEqual(session.transactionMode, TransactionMode.recurring)
        XCTAssertEqual(session.paymentConsentOptions?.nextTriggeredBy, .customer)
    }

    func testCheckoutReturnURLUsesResponse() {
        let session = makeCheckoutSession(
            response: makeCheckoutResponse(returnURL: URL(string: "https://checkout.example/return"))
        )
        XCTAssertEqual(session.returnURL, "https://checkout.example/return")
    }

    func testDecodeAvailablePaymentMethodsArray() throws {
        let data = Data("""
        {
          \(requiredCheckoutJSON),
          "configuration": {},
          "availablePaymentMethods": [
            { "name": "card", "cardSchemes": ["visa", "mastercard"] },
            { "name": "wechatpay" }
          ]
        }
        """.utf8)
        let response = try JSONDecoder().decode(RequestCheckoutResponse.self, from: data)
        let methods = response.availablePaymentMethods
        XCTAssertEqual(methods?.map(\.name), ["card", "wechatpay"])
        XCTAssertEqual(methods?[0].cardSchemes, ["visa", "mastercard"])
    }

    func testDecodePaymentConsentList() throws {
        let data = Data("""
        {
          \(requiredCheckoutJSON),
          "configuration": {},
          "clientSecret": "pa-secret",
          "paymentConsentList": [{
            "id": "cst_1",
            "status": "VERIFIED",
            "paymentMethod": {
              "type": "card",
              "id": "mtd_1",
              "card": {
                "bin": "411111",
                "brand": "visa",
                "last4": "1111",
                "numberType": "PAN",
                "expiryMonth": "12",
                "expiryYear": "2030",
                "name": "Jane Doe"
              },
              "applepay": {}
            }
          }]
        }
        """.utf8)
        let response = try JSONDecoder().decode(RequestCheckoutResponse.self, from: data)
        XCTAssertEqual(response.clientSecret, "pa-secret")
        XCTAssertEqual(response.paymentConsentList?.first?.id, "cst_1")
        XCTAssertEqual(response.paymentConsentList?.first?.status, "VERIFIED")
        let method = response.paymentConsentList?.first?.paymentMethod
        XCTAssertEqual(method?.type, "card")
        XCTAssertEqual(method?.id, "mtd_1")
        XCTAssertEqual(method?.card?.bin, "411111")
        XCTAssertEqual(method?.card?.brand, "visa")
        XCTAssertEqual(method?.card?.last4, "1111")
        XCTAssertEqual(method?.card?.numberType, "PAN")
        XCTAssertEqual(method?.card?.expiryMonth, "12")
        XCTAssertEqual(method?.card?.expiryYear, "2030")
        XCTAssertEqual(method?.card?.name, "Jane Doe")
    }

    func testDecodeUIOptionsKeepsColorBrand() throws {
        let data = Data("""
        {
          \(requiredCheckoutJSON),
          "configuration": {},
          "uiOptions": {
            "colorBackground": "#F5F6F7",
            "colorBrand": "#FC2EFF",
            "colorText": "#738FAB",
            "displayName": "junhui-test",
            "primaryLogoUrl": "https://example.com/logo.png",
            "squareLogoUrl": "https://example.com/square.png"
          }
        }
        """.utf8)
        let response = try JSONDecoder().decode(RequestCheckoutResponse.self, from: data)
        XCTAssertEqual(response.uiOptions?.colorBrand, "#FC2EFF")
        XCTAssertNil(response.uiOptions?.locale)
    }

    func testDecodePaymentOptions() throws {
        let data = Data("""
        {
          \(requiredCheckoutJSON),
          "configuration": {
            "paymentOptions": {
              "authorizationType": "PRE_AUTH",
              "supportedCardNetworks": ["visa", "mastercard"],
              "paymentMethodSave": { "mode": "COLLECT_CONSENT", "nextTriggeredBy": "customer" }
            }
          }
        }
        """.utf8)
        let response = try JSONDecoder().decode(RequestCheckoutResponse.self, from: data)
        let paymentOptions = response.configuration.paymentOptions
        XCTAssertEqual(paymentOptions?.authorizationType, .preAuth)
        XCTAssertEqual(paymentOptions?.supportedCardNetworks, ["visa", "mastercard"])
        XCTAssertEqual(paymentOptions?.paymentMethodSave?.mode, .collectConsent)
        XCTAssertEqual(paymentOptions?.paymentMethodSave?.nextTriggeredBy, .customer)
    }

    func testInit_withCustomParameters() {
        // Test initializing with custom parameters
        let consentOptions = PaymentConsentOptions(nextTriggeredBy: .merchant, merchantTriggerReason: .scheduled)
        let applePayOptions = AWXApplePayOptions()
        let billing = AWXPlaceDetails()

        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: mockCountryCode,
            applePayOptions: applePayOptions,
            autoCapture: false,
            billing: billing,
            lang: "zh-Hans",
            paymentConsentOptions: consentOptions,
            returnURL: mockReturnURL
        )
        
        // Verify properties set from initializer
        XCTAssertEqual(session.paymentIntent, mockPaymentIntent)
        XCTAssertEqual(session.paymentConsentOptions?.nextTriggeredBy, consentOptions.nextTriggeredBy)
        XCTAssertEqual(session.paymentConsentOptions?.merchantTriggerReason, consentOptions.merchantTriggerReason)
        XCTAssertFalse(session.autoCapture)
        XCTAssertEqual(session.countryCode, mockCountryCode)
        XCTAssertEqual(session.returnURL, mockReturnURL)
        XCTAssertEqual(session.lang, "zh-Hans")
        XCTAssertEqual(session.billing, billing)
        XCTAssertEqual(session.applePayOptions, applePayOptions)
    }
    
    // MARK: - PaymentIntentProvider Initialization Tests

    func testInit_withPaymentIntentProvider_defaultParameters() {
        // Create a mock payment intent provider
        let provider = MockPaymentIntentProvider(
            customerId: mockCustomerId,
            currency: "AUD",
            amount: NSDecimalNumber(value: 100)
        )

        let session = Session(
            paymentIntentProvider: provider,
            countryCode: mockCountryCode,
            returnURL: mockReturnURL
        )

        // Verify properties set from initializer
        XCTAssertNil(session.paymentIntent)
        XCTAssertNotNil(session.paymentIntentProvider)
        XCTAssertNil(session.paymentConsentOptions)
        XCTAssertTrue(session.autoCapture)
        XCTAssertEqual(session.countryCode, mockCountryCode)
        XCTAssertEqual(session.returnURL, mockReturnURL)
        XCTAssertNil(session.lang)
        XCTAssertNil(session.billing)
        XCTAssertNil(session.applePayOptions)
    }

    func testInit_withPaymentIntentProvider_customParameters() {
        // Create a mock payment intent provider
        let provider = MockPaymentIntentProvider(
            customerId: mockCustomerId,
            currency: "AUD",
            amount: NSDecimalNumber(value: 100)
        )

        let consentOptions = PaymentConsentOptions(nextTriggeredBy: .merchant, merchantTriggerReason: .scheduled)
        let applePayOptions = AWXApplePayOptions()
        let billing = AWXPlaceDetails()

        let session = Session(
            paymentIntentProvider: provider,
            countryCode: mockCountryCode,
            applePayOptions: applePayOptions,
            autoCapture: false,
            billing: billing,
            lang: "zh-Hans",
            paymentConsentOptions: consentOptions,
            returnURL: mockReturnURL
        )

        // Verify properties set from initializer
        XCTAssertNil(session.paymentIntent)
        XCTAssertNotNil(session.paymentIntentProvider)
        XCTAssertEqual(session.paymentConsentOptions?.nextTriggeredBy, consentOptions.nextTriggeredBy)
        XCTAssertEqual(session.paymentConsentOptions?.merchantTriggerReason, consentOptions.merchantTriggerReason)
        XCTAssertFalse(session.autoCapture)
        XCTAssertEqual(session.countryCode, mockCountryCode)
        XCTAssertEqual(session.returnURL, mockReturnURL)
        XCTAssertEqual(session.lang, "zh-Hans")
        XCTAssertEqual(session.billing, billing)
        XCTAssertEqual(session.applePayOptions, applePayOptions)
    }

    // MARK: - Overridden Methods Tests

    func testCustomerId() {
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: mockCountryCode,
            returnURL: mockReturnURL
        )
        
        XCTAssertEqual(session.customerId, mockCustomerId)
        
        // Test when customerId is nil
        mockPaymentIntent.customerId = nil
        XCTAssertNil(session.customerId)
    }
    
    func testCurrency() {
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: mockCountryCode,
            returnURL: mockReturnURL
        )
        
        XCTAssertEqual(session.currency, "AUD")
    }
    
    func testAmount() {
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: mockCountryCode,
            returnURL: mockReturnURL
        )
        
        XCTAssertEqual(session.amount, mockPaymentIntent.amount.decimalValue)
    }
    
    func testPaymentIntentId() {
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: mockCountryCode,
            returnURL: mockReturnURL
        )
        
        XCTAssertEqual(session.paymentIntentId, mockIntentId)
    }
    
    func testTransactionMode_oneOff() {
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: mockCountryCode,
            returnURL: mockReturnURL
        )
        
        XCTAssertEqual(session.transactionMode, TransactionMode.oneOff)
    }
    
    func testTransactionMode_recurring() {
        let consentOptions = PaymentConsentOptions(nextTriggeredBy: .merchant)
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: mockCountryCode,
            paymentConsentOptions: consentOptions,
            returnURL: mockReturnURL
        )

        XCTAssertEqual(session.transactionMode, TransactionMode.recurring)
    }

    func testCustomerId_withProvider() {
        let provider = MockPaymentIntentProvider(
            customerId: mockCustomerId,
            currency: "AUD",
            amount: NSDecimalNumber(value: 100)
        )

        let session = Session(
            paymentIntentProvider: provider,
            countryCode: mockCountryCode,
            returnURL: mockReturnURL
        )

        XCTAssertEqual(session.customerId, mockCustomerId)

        // Test with nil customerId
        let providerWithoutCustomer = MockPaymentIntentProvider(
            customerId: nil,
            currency: "AUD",
            amount: NSDecimalNumber(value: 100)
        )

        let sessionWithoutCustomer = Session(
            paymentIntentProvider: providerWithoutCustomer,
            countryCode: mockCountryCode,
            returnURL: mockReturnURL
        )

        XCTAssertNil(sessionWithoutCustomer.customerId)
    }

    func testCurrency_withProvider() {
        let provider = MockPaymentIntentProvider(
            customerId: mockCustomerId,
            currency: "USD",
            amount: NSDecimalNumber(value: 100)
        )

        let session = Session(
            paymentIntentProvider: provider,
            countryCode: mockCountryCode,
            returnURL: mockReturnURL
        )

        XCTAssertEqual(session.currency, "USD")
    }

    func testPaymentIntentId_withProvider() {
        let provider = MockPaymentIntentProvider(
            customerId: mockCustomerId,
            currency: "AUD",
            amount: NSDecimalNumber(value: 100)
        )

        let session = Session(
            paymentIntentProvider: provider,
            countryCode: mockCountryCode,
            returnURL: mockReturnURL
        )

        // Should return nil before payment intent is created
        XCTAssertNil(session.paymentIntentId)
    }

    func testPaymentIntentId_withCheckoutSession() {
        let session = Session(checkoutToken: "checkout-token")
        XCTAssertNil(session.paymentIntentId)

        var response = makeCheckoutResponse()
        session.apply(response)
        XCTAssertNil(session.paymentIntentId)

        response = RequestCheckoutResponse(
            sellerId: "seller",
            uiMode: "HOSTED",
            mode: .payment,
            status: .requested,
            expiresAt: "2026-10-26T00:00:00Z",
            configuration: .init(),
            dataCollection: .init(),
            paymentIntent: .init(id: "int_from_checkout")
        )
        session.apply(response)
        XCTAssertEqual(session.paymentIntentId, "int_from_checkout")
    }

    func testTransactionMode_withProvider_oneOff() {
        let provider = MockPaymentIntentProvider(
            customerId: mockCustomerId,
            currency: "AUD",
            amount: NSDecimalNumber(value: 100)
        )

        let session = Session(
            paymentIntentProvider: provider,
            countryCode: mockCountryCode,
            returnURL: mockReturnURL
        )

        XCTAssertEqual(session.transactionMode, TransactionMode.oneOff)
    }

    func testTransactionMode_withProvider_recurring() {
        let provider = MockPaymentIntentProvider(
            customerId: mockCustomerId,
            currency: "AUD",
            amount: NSDecimalNumber(value: 100)
        )

        let consentOptions = PaymentConsentOptions(nextTriggeredBy: .merchant)
        let session = Session(
            paymentIntentProvider: provider,
            countryCode: mockCountryCode,
            paymentConsentOptions: consentOptions,
            returnURL: mockReturnURL
        )

        XCTAssertEqual(session.transactionMode, TransactionMode.recurring)
    }

    private func makeCheckoutResponse(
        mode: RequestCheckoutResponse.Mode = .payment,
        status: RequestCheckoutResponse.Status = .requested,
        locale: String? = nil,
        amount: Decimal? = nil,
        currency: String? = nil,
        ipCountryCode: String? = nil,
        clientSecret: String? = nil,
        customerId: String? = nil,
        uiOptions: RequestCheckoutResponse.UIOptions? = nil,
        configuration: RequestCheckoutResponse.Configuration = .init(),
        customer: ContactInfo? = nil,
        returnURL: URL? = nil
    ) -> RequestCheckoutResponse {
        RequestCheckoutResponse(
            sellerId: "seller",
            uiMode: "HOSTED",
            mode: mode,
            status: status,
            expiresAt: "2026-10-26T00:00:00Z",
            locale: locale,
            amount: amount,
            currency: currency,
            ipCountryCode: ipCountryCode,
            clientSecret: clientSecret,
            customerId: customerId,
            uiOptions: uiOptions,
            configuration: configuration,
            dataCollection: .init(
                billingAddress: false,
                name: false,
                email: false,
                phoneNumber: false,
                taxId: false
            ),
            customer: customer,
            returnURL: returnURL
        )
    }

    private func makeCheckoutSession(
        checkoutToken: String = "checkout-token",
        response: RequestCheckoutResponse
    ) -> Session {
        let session = Session(checkoutToken: checkoutToken)
        session.apply(response)
        return session
    }
}

private let requiredCheckoutJSON = """
"sellerId": "seller", "uiMode": "HOSTED", "mode": "PAYMENT", "status": "REQUESTED", \
"expiresAt": "2026-10-26T00:00:00Z", \
"dataCollection": {"billingAddress": false, "name": false, "email": false, "phoneNumber": false, "taxId": false}
"""
