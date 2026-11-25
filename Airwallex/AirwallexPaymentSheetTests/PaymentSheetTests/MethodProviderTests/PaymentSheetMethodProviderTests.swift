//
//  PaymentSheetMethodProviderTests.swift
//  PaymentTests
//
//  Created by Weiping Li on 2025/4/2.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexPayment
@testable import AirwallexPaymentSheet
import Combine
import UIKit
import XCTest

@MainActor class PaymentSheetMethodProviderTests: XCTestCase {

    var provider: PaymentSheetMethodProvider!
    var mockMethodTypesData: Data!
    var mockConsentsData: Data!
    var mockOneOffSession: Session!
    var mockPaymentIntent: PaymentIntent!
    var apiClient: MockAPIClient!
    var updates: [PaymentMethodProviderUpdateType]!
    var cancellable: AnyCancellable?
    
    override func setUp() {
        super.setUp()
        
        mockMethodTypesData = Bundle.dataOfFile("method_types")!
        mockConsentsData = Bundle.dataOfFile("payment_consents")!
        
        mockPaymentIntent = PaymentIntent(
            id: "intent_id",
            status: .requiresPaymentMethod,
            amount: 1,
            currency: "AUD",
            clientSecret: "client_secret"
        )
        mockOneOffSession = Session(paymentIntent: mockPaymentIntent, countryCode: "AU")
        apiClient = MockAPIClient()
        stubMethodTypes(mockMethodTypesData)
        stubConsents(mockConsentsData)
        apiClient.disablePaymentConsent.handler = { request in
            PaymentConsent(id: request.id)
        }
        provider = makeProvider()
        updates = [PaymentMethodProviderUpdateType]()
        cancellable = provider.updatePublisher.sink { [weak self] update in
            self?.updates.append(update)
        }
    }
    
    override func tearDown() {
        super.tearDown()
        updates = nil
    }

    private func makeProvider(
        isApplePayShownAsPrimaryButton: Bool = true,
        paymentMethods: [String]? = nil,
        hidePaymentConsents: Bool = false
    ) -> PaymentSheetMethodProvider {
        PaymentSheetMethodProvider(
            context: PaymentContext(session: mockOneOffSession, hostViewController: nil, apiClient: apiClient),
            isApplePayShownAsPrimaryButton: isApplePayShownAsPrimaryButton,
            paymentMethods: paymentMethods,
            hidePaymentConsents: hidePaymentConsents
        )
    }

    private func stubMethodTypes(_ data: Data) {
        apiClient.getPaymentMethodTypes.handler = { _ in
            let decoder = JSONDecoder()
            decoder.keyDecodingStrategy = .convertFromSnakeCase
            return try decoder.decode(PagedResponse<PaymentMethodTypeConfig>.self, from: data)
        }
    }

    private func stubConsents(_ data: Data) {
        apiClient.getPaymentConsents.handler = { _ in
            let decoder = JSONDecoder()
            decoder.keyDecodingStrategy = .convertFromSnakeCase
            return try decoder.decode(PagedResponse<PaymentConsent>.self, from: data)
        }
    }
    
    func testFetchPaymentMethod() async {
        do {
            try await provider.getPaymentMethodTypes()
        } catch {
            XCTFail()
        }
        
        XCTAssertEqual(provider.methods.count, 13)
        XCTAssertEqual(provider.selectedMethod?.name, provider.methods.first { $0.name != PaymentMethodKeys.applePay }?.name)
        XCTAssertEqual(provider.consents.count, 0)// no paymentIntent
        XCTAssertTrue(provider.session === mockOneOffSession)
        XCTAssertEqual(provider.selectedMethod?.transactionMode, mockOneOffSession.transactionMode.rawValue)
        XCTAssertEqual(provider.selectedMethod?.transactionMode, provider.session.transactionMode.rawValue)
        XCTAssertFalse(provider.isApplePayAvailable)
        XCTAssertNil(provider.applePayMethodType)

        guard case PaymentMethodProviderUpdateType.methodSelected(_) = updates.first!,
              case PaymentMethodProviderUpdateType.listUpdated = updates.last! else {
            XCTFail()
            return
        }
        // assert filter wechatpay
        XCTAssertNil(provider.method(named: "wechatpay"))
        // assert filter unsupported method
        XCTAssertNil(provider.method(named: "airwallex_pay"))
        XCTAssertNil(provider.method(named: "googlepay"))
        // assert filter mismatch transaction mode
        XCTAssertNil(provider.method(named: "test_recurring"))
    }
    
    func testFetchPaymentConsents() async throws {
        mockPaymentIntent = mockPaymentIntent.with(customerId: "customer_id")
        mockOneOffSession.paymentIntent = mockPaymentIntent
        stubConsents(Bundle.dataOfFile("payment_consents_mix")!)
        do {
            try await provider.getPaymentMethodTypes()
        } catch {
            XCTFail()
        }
        
        XCTAssertTrue(provider.session === mockOneOffSession)
        // we only handle consents of card, consents created from other payment methods (e.g. alipayhk or applepay) should be filtered
        XCTAssertNil(provider.consents.first(where: { $0.paymentMethod?.type != PaymentMethodKeys.card }))
        // assert no duplicate consent
        XCTAssertEqual(
            provider.consents.reduce(into: Set<String>(), { $0.insert($1.paymentMethod?.card?.fingerprint ?? "foo") }).count,
            provider.consents.count)
        
        // assert CIT prioritize MIT
        let fingerprint = "RZIQ1oT3j70T7OtvANY8YIz7FKM="
        guard let consent = provider.consents.first(where: { $0.paymentMethod?.card?.fingerprint == fingerprint }) else {
            XCTFail("CIT consent not found")
            return
        }
        
        XCTAssertEqual(consent.nextTriggeredBy, NextTriggerBy.customer)
        // check fallback to MIT consenty
        let count  = provider.consents.count
        try await provider.disable(consent: consent)
        guard let consent = provider.consents.first(where: { $0.paymentMethod?.card?.fingerprint == fingerprint }) else {
            XCTFail("MIT consent not found")
            return
        }
        XCTAssertEqual(consent.nextTriggeredBy, NextTriggerBy.merchant)
        XCTAssertEqual(
            provider.consents.count,
            count
        )
        
        // verify CIT & MIT consent all deleted
        try await provider.disable(consent: consent)
        XCTAssertNil(provider.consents.first(where: { $0.paymentMethod?.card?.fingerprint == fingerprint }))
        XCTAssertEqual(
            provider.consents.count,
            count - 1
        )
    }
    
    func testMethodFilterOnSession() async {
        mockPaymentIntent = mockPaymentIntent.with(customerId: "customer_id")
        mockOneOffSession.paymentIntent = mockPaymentIntent
        provider.paymentMethods = ["alipaycn", "alipayhk", "card"]
        do {
            try await provider.getPaymentMethodTypes()
        } catch {
            XCTFail()
        }
        
        XCTAssertEqual(provider.methods.count, 3)
        XCTAssertEqual(provider.consents.count, 2)
        XCTAssertEqual(provider.selectedMethod?.name, provider.paymentMethods?.first)
        XCTAssertEqual(provider.methods.map { $0.name.lowercased() }, provider.paymentMethods)
    }
    
    func testMethodFilterOnSession_withoutNoCard() async {
        provider.paymentMethods = ["alipayhk", "atome", "alipaycn"]
        do {
            try await provider.getPaymentMethodTypes()
        } catch {
            XCTFail()
        }
        
        XCTAssertEqual(provider.methods.count, 3)
        XCTAssertEqual(provider.consents.count, 0)
        XCTAssertEqual(provider.selectedMethod?.name, provider.paymentMethods?.first)
        XCTAssertEqual(provider.methods.map { $0.name.lowercased() }, provider.paymentMethods)
    }
    
    func testFetchPaymentMethodWithApplePayOptions() async {
        mockOneOffSession = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            applePayOptions: ApplePayOptions(merchantIdentifier: "123")
        )
        provider = makeProvider()
        updates = []
        cancellable = provider.updatePublisher.sink { [weak self] update in
            self?.updates.append(update)
        }
        do {
            try await provider.getPaymentMethodTypes()
        } catch {
            XCTFail()
        }
        
        XCTAssertEqual(provider.methods.count, 14)
        XCTAssertEqual(provider.selectedMethod?.name, provider.methods.first { $0.name != PaymentMethodKeys.applePay }?.name)
        XCTAssertEqual(provider.consents.count, 0)
        XCTAssertTrue(provider.session === mockOneOffSession)
        XCTAssertEqual(provider.selectedMethod?.transactionMode, mockOneOffSession.transactionMode.rawValue)
        XCTAssertEqual(provider.selectedMethod?.transactionMode, provider.session.transactionMode.rawValue)
        XCTAssertTrue(provider.isApplePayAvailable)
        XCTAssertNotNil(provider.applePayMethodType)

        guard case PaymentMethodProviderUpdateType.methodSelected(_) = updates.first!,
              case PaymentMethodProviderUpdateType.listUpdated = updates.last! else {
            XCTFail()
            return
        }
    }
    
    func testFetchPaymentMethodWithApplePayOptionsAndCustomerId() async {
        mockPaymentIntent = mockPaymentIntent.with(customerId: "customer_id")
        mockOneOffSession.paymentIntent = mockPaymentIntent
        mockOneOffSession = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            applePayOptions: ApplePayOptions(merchantIdentifier: "123")
        )
        provider = makeProvider()
        updates = []
        cancellable = provider.updatePublisher.sink { [weak self] update in
            self?.updates.append(update)
        }
        do {
            try await provider.getPaymentMethodTypes()
        } catch {
            XCTFail()
        }
        
        XCTAssertEqual(provider.methods.count, 14)
        XCTAssertEqual(provider.selectedMethod?.name, provider.methods.first { $0.name != PaymentMethodKeys.applePay }?.name)
        XCTAssertEqual(provider.consents.count, 2)
        XCTAssertTrue(provider.session === mockOneOffSession)
        XCTAssertEqual(provider.selectedMethod?.transactionMode, mockOneOffSession.transactionMode.rawValue)
        XCTAssertEqual(provider.selectedMethod?.transactionMode, provider.session.transactionMode.rawValue)
        XCTAssertTrue(provider.isApplePayAvailable)
        XCTAssertNotNil(provider.applePayMethodType)

        guard case PaymentMethodProviderUpdateType.methodSelected(_) = updates.first!,
              case PaymentMethodProviderUpdateType.listUpdated = updates.last! else {
            XCTFail()
            return
        }
    }

    func testChangeSelectedMethod() async {
        do {
            try await provider.getPaymentMethodTypes()
        } catch {
            XCTFail()
        }

        XCTAssertEqual(provider.selectedMethod?.name, provider.methods.first { $0.name != PaymentMethodKeys.applePay }?.name)
        guard updates.count == 2 else {
            XCTFail("incorrect udpate count")
            return
        }
        guard case PaymentMethodProviderUpdateType.methodSelected(_) = updates.first!,
              case PaymentMethodProviderUpdateType.listUpdated = updates.last! else {
            XCTFail()
            return
        }
        updates.removeAll()
        let newSelectedMethod = provider.methods.last { $0.name != PaymentMethodKeys.applePay }
        provider.selectedMethod = newSelectedMethod
        guard let update = updates.first else {
            XCTFail("no udpate observed")
            return
        }
        guard case PaymentMethodProviderUpdateType.methodSelected(_) = update else {
            XCTFail()
            return
        }
    }

    func testIsApplePayShownAsPrimaryButton_WhenTrue_SelectsFirstNonApplePayMethod() async {
        mockOneOffSession = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            applePayOptions: ApplePayOptions(merchantIdentifier: "123")
        )

        let testProvider = makeProvider(
            isApplePayShownAsPrimaryButton: true,
            paymentMethods: [PaymentMethodKeys.applePay, PaymentMethodKeys.card],
            hidePaymentConsents: true
        )
        do {
            try await testProvider.getPaymentMethodTypes()
        } catch {
            XCTFail()
        }

        // Apple Pay is the primary button, so the default selection skips it
        XCTAssertEqual(testProvider.selectedMethod?.name, PaymentMethodKeys.card)
    }

    func testIsApplePayShownAsPrimaryButton_WhenFalse_SelectsApplePay() async {
        mockOneOffSession = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            applePayOptions: ApplePayOptions(merchantIdentifier: "123")
        )

        let testProvider = makeProvider(
            isApplePayShownAsPrimaryButton: false,
            paymentMethods: [PaymentMethodKeys.applePay, PaymentMethodKeys.card],
            hidePaymentConsents: true
        )
        do {
            try await testProvider.getPaymentMethodTypes()
        } catch {
            XCTFail()
        }

        // Apple Pay stays in the method list and is the default selection
        XCTAssertEqual(testProvider.methods.first?.name, PaymentMethodKeys.applePay)
        XCTAssertEqual(testProvider.selectedMethod?.name, PaymentMethodKeys.applePay)
    }

    func testIsApplePayShownAsPrimaryButton_DefaultValue_IsTrue() {
        let testProvider = makeProvider()

        XCTAssertTrue(testProvider.isApplePayShownAsPrimaryButton)
    }
}
