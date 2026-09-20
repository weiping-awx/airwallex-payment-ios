//
//  MockProviderFactory.swift
//  AirwallexPaymentTests
//
//  Created by Weiping Li on 2025/8/29.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexPayment
import Foundation

class MockProviderFactory: ProviderFactoryProtocol {

    var mockApplePayProvider: ApplePayProviderProtocol?
    var mockCardProvider: CardProviderProtocol?
    var mockRedirectProvider: RedirectProviderProtocol?

    var applePayProviderCalled = false
    var cardProviderCalled = false
    var redirectProviderCalled = false

    func applePayProvider(delegate: any PaymentProviderDelegate,
                          session: Session) -> ApplePayProviderProtocol {
        applePayProviderCalled = true

        if let mockProvider = mockApplePayProvider {
            return mockProvider
        }

        return MockApplePayProvider(
            delegate: delegate,
            session: session
        )
    }

    func cardProvider(delegate: any PaymentProviderDelegate,
                      session: Session) -> CardProviderProtocol {
        cardProviderCalled = true

        if let mockProvider = mockCardProvider {
            return mockProvider
        }

        return MockCardProvider(
            delegate: delegate,
            session: session
        )
    }

    func redirectProvider(delegate: any PaymentProviderDelegate,
                          session: Session) async throws -> RedirectProviderProtocol {
        redirectProviderCalled = true

        if let mockProvider = mockRedirectProvider {
            return mockProvider
        }

        return MockRedirectProvider(
            delegate: delegate,
            session: session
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
