//
//  RetrieveCheckoutSessionRequest.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

package final class RetrieveCheckoutSessionRequest: APIRequest {
    package override var credential: APICredential { .checkoutToken }
    package override var baseURL: APIBaseURL { .checkout }

    package override var path: String {
        "/api/v1/payer/checkout_sessions"
    }
}
