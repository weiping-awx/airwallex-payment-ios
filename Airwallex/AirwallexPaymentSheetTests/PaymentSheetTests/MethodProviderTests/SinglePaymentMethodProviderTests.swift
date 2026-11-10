//
//  SinglePaymentMethodProviderTests.swift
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

@MainActor class SinglePaymentMethodProviderTests: XCTestCase {

    var provider: SinglePaymentMethodProvider!
    var mockData: Data!
    var mockSession: Session!
    var apiClient: MockAPIClient!
    var updates: [PaymentMethodProviderUpdateType]!
    var cancellable: AnyCancellable?
    
    override func setUp() {
        super.setUp()
        
        mockSession = TestSessionFactory.session()
        mockData = Bundle.dataOfFile("method_type_card")!
        apiClient = MockAPIClient()
        stubMethodType(mockData)
        provider = makeProvider(supportedCardBrands: AWXCardBrand.allAvailable)
        updates = [PaymentMethodProviderUpdateType]()
        cancellable = provider.updatePublisher.sink { [weak self] update in
            self?.updates.append(update)
        }
    }

    private func makeProvider(
        session: Session? = nil,
        name: String = PaymentMethodKeys.card,
        supportedCardBrands: [AWXCardBrand]? = nil
    ) -> SinglePaymentMethodProvider {
        SinglePaymentMethodProvider(
            context: PaymentContext(session: session ?? mockSession, hostViewController: nil, apiClient: apiClient),
            name: name,
            supportedCardBrands: supportedCardBrands
        )
    }

    private func stubMethodType(_ data: Data) {
        apiClient.getPaymentMethodSchema.handler = { _ in
            AWXGetPaymentMethodTypeResponse.parse(data) as! AWXGetPaymentMethodTypeResponse
        }
    }
    
    func testNilForSupportedCardBrand() async {
        provider = makeProvider()
        do {
            try await provider.getPaymentMethodTypes()
        } catch {
            XCTFail()
        }
        XCTAssertEqual(provider.selectedMethod?.cardSchemes.map { $0.name },
                       AWXCardScheme.allAvailable.map { $0.name })
    }

    func testCardDisplayNameUsesSelectedLanguage() async throws {
        let session = Session(
            paymentIntent: PaymentIntent(id: "int_test", status: .requiresPaymentMethod, clientSecret: "client_secret"),
            countryCode: "AU",
            lang: "ja-JP"
        )
        provider = makeProvider(session: session)
        try await provider.getPaymentMethodTypes()
        XCTAssertEqual(provider.methods.first?.displayName, "カード")
        XCTAssertEqual(provider.language, .japanese)
        XCTAssertEqual(provider.language, session.resolvedPaymentLanguage)
    }
    
    func testSupportedCardBrands() async {
        provider = makeProvider(supportedCardBrands: [.amex, .visa, .mastercard])
        do {
            try await provider.getPaymentMethodTypes()
        } catch {
            XCTFail()
        }
        // Maestro is appended because the supported brands include Mastercard
        XCTAssertEqual(provider.selectedMethod?.cardSchemes.map { $0.name },
                       [AWXCardBrand.amex, AWXCardBrand.visa, AWXCardBrand.mastercard, AWXCardBrand.maestro].map { $0.rawValue })
    }

    func testMaestroNotAddedWithoutMastercard() async {
        provider = makeProvider(supportedCardBrands: [.visa, .unionPay])
        do {
            try await provider.getPaymentMethodTypes()
        } catch {
            XCTFail()
        }
        XCTAssertEqual(provider.selectedMethod?.cardSchemes.map { $0.name },
                       [AWXCardBrand.visa, AWXCardBrand.unionPay].map { $0.rawValue })
    }

    func testFetchPaymentMethod() async {
        do {
            try await provider.getPaymentMethodTypes()
        } catch {
            XCTFail()
        }
        let model: AWXPaymentMethodType = Bundle.decode(file: "method_type_card")!
        XCTAssert(provider.methods.count == 1)
        XCTAssert(provider.selectedMethod?.name == model.name)
        XCTAssertEqual(provider.methods.first?.name, model.name)
        guard case PaymentMethodProviderUpdateType.methodSelected(_) = updates.first!,
              case PaymentMethodProviderUpdateType.listUpdated = updates.last! else {
            XCTFail()
            return
        }
        
        XCTAssertTrue(provider.session === mockSession)
        XCTAssertEqual(provider.selectedMethod?.transactionMode, mockSession.transactionMode)
        XCTAssertEqual(provider.selectedMethod?.transactionMode, provider.session.transactionMode)
        XCTAssertFalse(provider.isApplePayAvailable)
        XCTAssertNil(provider.applePayMethodType)
        XCTAssertEqual(provider.method(named: PaymentMethodKeys.card), provider.selectedMethod)
        XCTAssertEqual(provider.selectedMethod?.cardSchemes.map { $0.name },
                       AWXCardScheme.allAvailable.map { $0.name })
    }

    func testfetchPaymentMethodDetailsMultipleTimes() async {
        do {
            async let methodDetail1 = provider.getPaymentMethodTypeDetails(name: provider.name)
            async let methodDetail2 = provider.getPaymentMethodTypeDetails(name: provider.name)
            _ = try await (provider.getPaymentMethodTypes(), methodDetail1, methodDetail2)
        } catch {
            XCTFail()
        }
    }

    func testFetchOnlineBankingPaymentMethod() async {
        stubMethodType(Bundle.dataOfFile("method_type_online_banking")!)

        mockSession = TestSessionFactory.session(lang: "ja-JP")
        provider = makeProvider(session: mockSession, name: "online_banking")
        updates = [PaymentMethodProviderUpdateType]()
        cancellable = provider.updatePublisher.sink { [weak self] update in
            self?.updates.append(update)
        }

        do {
            try await provider.getPaymentMethodTypes()
        } catch {
            XCTFail("Failed to fetch online banking payment method: \(error)")
        }

        let model: AWXPaymentMethodType = Bundle.decode(file: "method_type_online_banking")!

        XCTAssertEqual(provider.methods.count, 1)
        XCTAssertEqual(provider.selectedMethod?.name, "online_banking")
        XCTAssertEqual(provider.selectedMethod?.displayName, model.displayName)
        XCTAssertEqual(provider.methods.first?.name, model.name)
        XCTAssertTrue(provider.selectedMethod?.resources.hasSchema ?? false)

        guard case PaymentMethodProviderUpdateType.methodSelected(_) = updates.first!,
              case PaymentMethodProviderUpdateType.listUpdated = updates.last! else {
            XCTFail("Expected methodSelected and listUpdated updates")
            return
        }

        XCTAssertTrue(provider.session === mockSession)
        XCTAssertEqual(provider.language, .japanese)
        XCTAssertEqual(apiClient.getPaymentMethodSchema.requests.last?.lang, "ja")
        XCTAssertEqual(provider.selectedMethod?.transactionMode, mockSession.transactionMode)
        XCTAssertFalse(provider.isApplePayAvailable)
        XCTAssertNil(provider.applePayMethodType)
        XCTAssertEqual(provider.method(named: "online_banking"), provider.selectedMethod)
    }
}
