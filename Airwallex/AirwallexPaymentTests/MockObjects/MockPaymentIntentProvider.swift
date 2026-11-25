//
//  MockPaymentIntentProvider.swift
//  Airwallex
//
//  Created by Weiping Li on 11/11/25.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexPayment
import Foundation

// MARK: - Mock Payment Intent Provider

class MockPaymentIntentProvider: PaymentIntentProvider {
    let customerId: String?
    let currency: String
    let amount: Decimal

    init(customerId: String?, currency: String, amount: Decimal) {
        self.customerId = customerId
        self.currency = currency
        self.amount = amount
    }

    func createPaymentIntent() async throws -> PaymentIntent {
        PaymentIntent(
            id: "test_intent_from_provider_\(UUID().uuidString)",
            status: .requiresPaymentMethod,
            amount: amount,
            currency: currency,
            customerId: customerId,
            clientSecret: "test_client_secret_\(UUID().uuidString)"
        )
    }
}

class MockPaymentIntentProviderWithError: PaymentIntentProvider {
    var customerId: String? { "error_customer" }
    var currency: String { "USD" }
    var amount: Decimal { 100 }

    func createPaymentIntent() async throws -> PaymentIntent {
        throw NSError(
            domain: "TestErrorDomain",
            code: -1,
            userInfo: [NSLocalizedDescriptionKey: "Mock provider error"]
        )
    }
}
