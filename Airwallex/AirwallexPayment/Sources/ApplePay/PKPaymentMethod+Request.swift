//
//  PKPaymentMethod+Request.swift
//  AirwallexPayment
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation
import PassKit

extension PKPaymentMethod {
    /// Card type name sent with an Apple Pay confirm request.
    func typeNameForRequest() -> String {
        switch type {
        case .credit:
            return "credit"
        case .debit:
            return "debit"
        case .eMoney:
            return "emoney"
        case .prepaid:
            return "prepaid"
        case .store:
            return "store"
        case .unknown:
            return "unknown"
        @unknown default:
            return "unknown"
        }
    }
}
