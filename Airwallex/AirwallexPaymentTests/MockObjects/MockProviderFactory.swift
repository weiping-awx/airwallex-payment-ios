//
//  MockProviderFactory.swift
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
import Foundation

class MockProviderFactory: ProviderFactoryProtocol {

    var mockApplePayProvider: ApplePayProviderProtocol?
    var mockCardProvider: CardProviderProtocol?
    var mockRedirectProvider: RedirectProviderProtocol?

    var applePayProviderCalled = false
    var cardProviderCalled = false
    var redirectProviderCalled = false

    @MainActor
    func applePayProvider(context: PaymentContext) -> ApplePayProviderProtocol {
        applePayProviderCalled = true

        if let mockProvider = mockApplePayProvider {
            return mockProvider
        }

        return MockApplePayProvider(session: context.session as! Session)
    }

    func cardProvider(delegate: any PaymentProviderDelegate,
                      context: PaymentContext) -> CardProviderProtocol {
        cardProviderCalled = true

        if let mockProvider = mockCardProvider {
            return mockProvider
        }

        return MockCardProvider(
            delegate: delegate,
            session: context.session as! Session
        )
    }

    func redirectProvider(delegate: any PaymentProviderDelegate,
                          context: PaymentContext) async throws -> RedirectProviderProtocol {
        redirectProviderCalled = true

        if let mockProvider = mockRedirectProvider {
            return mockProvider
        }

        return MockRedirectProvider(
            delegate: delegate,
            session: context.session as! Session
        )
    }

    func reset() {
        applePayProviderCalled = false
        cardProviderCalled = false
        redirectProviderCalled = false
        mockApplePayProvider = nil
        mockCardProvider = nil
        mockRedirectProvider = nil
    }
}
