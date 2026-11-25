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

extension PaymentIntentProvider {
    static func mock(
        customerId: String?,
        currency: String,
        amount: Decimal
    ) -> PaymentIntentProvider {
        PaymentIntentProvider(
            amount: amount,
            currency: currency,
            customerId: customerId
        ) {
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

    static func mockWithError() -> PaymentIntentProvider {
        PaymentIntentProvider(
            amount: 100,
            currency: "USD",
            customerId: "error_customer"
        ) {
            throw NSError(
                domain: "TestErrorDomain",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Mock provider error"]
            )
        }
    }
}
