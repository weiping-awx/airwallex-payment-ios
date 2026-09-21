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
    
    private var mockPaymentIntent: AWXPaymentIntent!
    private var mockSession: Session!
    private var mockDelegate: MockProviderDelegate!
    private var mockMethodType: AWXPaymentMethodType!
    private var factory: ProviderFactory!
    
    // MARK: - Setup & Teardown
    
    override func setUp() {
        super.setUp()
        
        // Create mock payment intent
        let paymentIntent = AWXPaymentIntent()
        paymentIntent.id = "test_intent_id"
        paymentIntent.amount = NSDecimalNumber(string: "10.00")
        paymentIntent.currency = "USD"
        paymentIntent.clientSecret = "mock_client_secret"
        paymentIntent.customerId = "customer_id"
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
        let methodType = AWXPaymentMethodType()
        methodType.name = AWXCardKey
        methodType.displayName = "Card"
        methodType.cardSchemes = AWXCardScheme.allAvailable
        mockMethodType = methodType
        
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
    
    func testApplePayProviderWithUnifiedSession() {
        // Configure for Apple Pay
        mockMethodType.name = AWXApplePayKey
        
        // Get provider
        let provider = factory.applePayProvider(
            context: PaymentContext(session: mockSession, hostViewController: mockDelegate)
        )
        
        // Verify correct provider type
        XCTAssertTrue(provider is ApplePayProvider)
    }
    
    // MARK: - Card Provider Tests
    
    func testCardProviderWithUnifiedSession() {
        // Configure for Card payment
        mockMethodType.name = AWXCardKey
        
        // Get provider
        let provider = factory.cardProvider(
            delegate: mockDelegate,
            context: PaymentContext(session: mockSession, hostViewController: nil)
        )
        
        // Verify correct provider type
        XCTAssertTrue(provider is CardProvider)
    }
    
    // MARK: - Redirect Provider Tests
    
    func testRedirectProviderWithUnifiedSession() async throws {
        // Configure for redirect payment
        mockMethodType.name = "paypal"
        mockMethodType.resources = AWXResources()
        mockMethodType.resources.hasSchema = true
        
        // Get provider
        let provider = try await factory.redirectProvider(
            delegate: mockDelegate,
            context: PaymentContext(session: mockSession, hostViewController: nil)
        )
        
        XCTAssertTrue(provider is LPMProvider)
    }
    
    // MARK: - Edge Cases
    
    func testProviderFactoryWithNilMethodType() async throws {
        // Test with nil method type
        
        // Apple Pay Provider
        let applePayProvider = factory.applePayProvider(
            context: PaymentContext(session: mockSession, hostViewController: mockDelegate)
        )
        XCTAssertNotNil(applePayProvider)
        
        // Card Provider
        let cardProvider = factory.cardProvider(
            delegate: mockDelegate,
            context: PaymentContext(session: mockSession, hostViewController: nil)
        )
        XCTAssertNotNil(cardProvider)
        
        // Redirect Provider
        let redirectProvider = try await factory.redirectProvider(
            delegate: mockDelegate,
            context: PaymentContext(session: mockSession, hostViewController: nil)
        )
        XCTAssertNotNil(redirectProvider)
    }
    
    func testProviderFactoryWithRecurringSession() async throws {
        // Setup recurring session
        let consentOptions = PaymentConsentOptions(nextTriggeredBy: .merchantType)
        mockSession = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            paymentConsentOptions: consentOptions,
            returnURL: "https://example.com"
        )
        
        // Verify with all provider types
        
        // Apple Pay Provider
        mockMethodType.name = AWXApplePayKey
        let applePayProvider = factory.applePayProvider(
            context: PaymentContext(session: mockSession, hostViewController: mockDelegate)
        )
        XCTAssertTrue(applePayProvider is ApplePayProvider)
        
        // Card Provider
        mockMethodType.name = AWXCardKey
        let cardProvider = factory.cardProvider(
            delegate: mockDelegate,
            context: PaymentContext(session: mockSession, hostViewController: nil)
        )
        XCTAssertTrue(cardProvider is CardProvider)
        
        // Redirect Provider
        mockMethodType.name = "paypal"
        let redirectProvider = try await factory.redirectProvider(
            delegate: mockDelegate,
            context: PaymentContext(session: mockSession, hostViewController: nil)
        )
        XCTAssertTrue(redirectProvider is LPMProvider)
    }
}
