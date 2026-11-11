//
//  ProviderFactoryTests.swift
//  AirwallexPaymentTests
//
//  Created by Weiping Li on 2025/8/29.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
#if canImport(AirwallexCoreSwift)
import AirwallexCoreSwift
#endif
@testable import AirwallexPayment
import UIKit
import XCTest

@MainActor
class ProviderFactoryTests: XCTestCase {
    
    // MARK: - Properties
    
    private var mockPaymentIntent: PaymentIntent!
    private var mockSession: Session!
    private var mockDelegate: MockProviderDelegate!
    private var mockMethodType: PaymentMethodTypeConfig!
    private var factory: ProviderFactory!
    
    // MARK: - Setup & Teardown
    
    override func setUp() {
        super.setUp()
        
        // Create mock payment intent
        let paymentIntent = PaymentIntent(
            id: "test_intent_id",
            status: .requiresPaymentMethod,
            amount: Decimal(string: "10.00"),
            currency: "USD",
            customerId: "customer_id",
            clientSecret: "mock_client_secret"
        )
        mockPaymentIntent = paymentIntent
        
        // Create mock unified session
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "US",
            returnURL: "https://example.com"
        )
        mockSession = session
        
        // Create mock delegate
        mockDelegate = MockProviderDelegate()
        
        // Create mock payment method type
        mockMethodType = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "Card",
            cardSchemes: AWXCardBrand.allAvailable.map(\.rawValue),
            resources: .init()
        )
        
        // Create factory instance
        factory = ProviderFactory()
    }
    
    override func tearDown() {
        mockPaymentIntent = nil
        mockSession = nil
        mockDelegate = nil
        mockMethodType = nil
        factory = nil
        super.tearDown()
    }
    
    // MARK: - Apple Pay Provider Tests
    
    func testApplePayProviderWithUnifiedSession() throws {
        // Configure for Apple Pay
        mockMethodType = mockMethodType.with(name: PaymentMethodKeys.applePay)
        
        // Get provider
        let provider = factory.applePayProvider(
            context: PaymentContext(session: mockSession, hostViewController: mockDelegate)
        )
        
        // Verify correct provider type
        XCTAssertTrue(provider is ApplePayProvider)
    }
    
    // MARK: - Card Provider Tests
    
    func testCardProviderWithUnifiedSession() throws {
        // Configure for Card payment
        mockMethodType = mockMethodType.with(name: PaymentMethodKeys.card)
        
        // Get provider
        let provider = factory.cardProvider(
            context: PaymentContext(session: mockSession, hostViewController: nil)
        )
        
        // Verify correct provider type
        XCTAssertTrue(provider is CardProvider)
    }
    
    // MARK: - Redirect Provider Tests
    
    func testRedirectProviderWithUnifiedSession() throws {
        // Configure for redirect payment
        mockMethodType = mockMethodType.with(name: "paypal", hasSchema: true)
        
        // Get provider
        let provider = factory.redirectProvider(
            context: PaymentContext(session: mockSession, hostViewController: nil)
        )
        
        XCTAssertTrue(provider is LPMProvider)
    }
    
    // MARK: - Edge Cases
    
    func testProviderFactoryWithNilMethodType() throws {
        // Test with nil method type
        
        // Apple Pay Provider
        let applePayProvider = factory.applePayProvider(
            context: PaymentContext(session: mockSession, hostViewController: mockDelegate)
        )
        XCTAssertNotNil(applePayProvider)
        
        // Card Provider
        let cardProvider = factory.cardProvider(
            context: PaymentContext(session: mockSession, hostViewController: nil)
        )
        XCTAssertNotNil(cardProvider)
        
        // Redirect Provider
        let redirectProvider = factory.redirectProvider(
            context: PaymentContext(session: mockSession, hostViewController: nil)
        )
        XCTAssertNotNil(redirectProvider)
    }
    
    func testProviderFactoryWithRecurringSession() throws {
        // Setup recurring session
        let consentOptions = PaymentConsentOptions(nextTriggeredBy: .merchant)
        mockSession = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            paymentConsentOptions: consentOptions,
            returnURL: "https://example.com"
        )
        
        // Verify with all provider types
        
        // Apple Pay Provider
        mockMethodType = mockMethodType.with(name: PaymentMethodKeys.applePay)
        let applePayProvider = factory.applePayProvider(
            context: PaymentContext(session: mockSession, hostViewController: mockDelegate)
        )
        XCTAssertTrue(applePayProvider is ApplePayProvider)
        
        // Card Provider
        mockMethodType = mockMethodType.with(name: PaymentMethodKeys.card)
        let cardProvider = factory.cardProvider(
            context: PaymentContext(session: mockSession, hostViewController: nil)
        )
        XCTAssertTrue(cardProvider is CardProvider)
        
        // Redirect Provider
        mockMethodType = mockMethodType.with(name: "paypal")
        let redirectProvider = factory.redirectProvider(
            context: PaymentContext(session: mockSession, hostViewController: nil)
        )
        XCTAssertTrue(redirectProvider is LPMProvider)
    }
}

private extension PaymentMethodTypeConfig {
    func with(name: String? = nil, hasSchema: Bool? = nil) -> PaymentMethodTypeConfig {
        PaymentMethodTypeConfig(
            name: name ?? self.name,
            displayName: displayName,
            transactionMode: transactionMode,
            active: active,
            cardSchemes: cardSchemes,
            resources: .init(hasSchema: hasSchema ?? resources.hasSchema, logoURL: resources.logoURL)
        )
    }
}
