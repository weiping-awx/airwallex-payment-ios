//
//  MockPaymentIntentProvider.swift
//  Airwallex
//
//  Created by Weiping Li on 11/11/25.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexCoreSwift
import Foundation

// MARK: - Mock Payment Intent Provider

class MockPaymentIntentProvider: NSObject, PaymentIntentProvider {
    let customerId: String?
    let currency: String
    let amount: NSDecimalNumber

    init(customerId: String?, currency: String, amount: NSDecimalNumber) {
        self.customerId = customerId
        self.currency = currency
        self.amount = amount
    }

    func createPaymentIntent() async throws -> PaymentIntent {
        PaymentIntent(
            id: "test_intent_from_provider_\(UUID().uuidString)",
            status: .requiresPaymentMethod,
            amount: amount.decimalValue,
            currency: currency,
            customerId: customerId,
            clientSecret: "test_client_secret_\(UUID().uuidString)"
        )
    }
}

class MockPaymentIntentProviderWithError: NSObject, PaymentIntentProvider {
    var customerId: String? { "error_customer" }
    var currency: String { "USD" }
    var amount: NSDecimalNumber { NSDecimalNumber(value: 100) }

    func createPaymentIntent() async throws -> PaymentIntent {
        throw NSError(
            domain: "TestErrorDomain",
            code: -1,
            userInfo: [NSLocalizedDescriptionKey: "Mock provider error"]
        )
    }
}
