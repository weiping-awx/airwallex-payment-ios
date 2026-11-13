//
//  RetrievePaymentIntentRequest.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// `GET /api/v1/pa/payment_intents/{id}`.
public final class RetrievePaymentIntentRequest: APIRequest {
    /// Payment Intent unique identifier.
    public let intentId: String

    public init(intentId: String) {
        self.intentId = intentId
        super.init()
    }

    package override var path: String {
        "/api/v1/pa/payment_intents/\(intentId)"
    }

    package override var keyDecodingStrategy: JSONDecoder.KeyDecodingStrategy { .convertFromSnakeCase }
}
