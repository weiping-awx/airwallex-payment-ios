//
//  APIErrorResponse.swift
//  AirwallexCore
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// Wire error body returned by the payment API.
package struct APIErrorResponse: Decodable, Equatable, Sendable {
    /// Error message. Nil when the payload omits it.
    package let message: String?

    /// Error code. Nil when the payload omits it.
    package let code: String?

    package init(message: String? = nil, code: String? = nil) {
        self.message = message
        self.code = code
    }
}
