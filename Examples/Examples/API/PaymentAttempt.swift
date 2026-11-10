//
//  PaymentAttempt.swift
//  Examples
//
//  Created by Weiping Li on 11/12/25.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import Airwallex
import Foundation

extension PaymentAttempt {
    var description: String {
        if let failureDetails {
            return failureDetails.description
        } else {
            return status.pollingDescription
        }
    }

    var isFinal: Bool {
        guard failureDetails == nil else {
            return true
        }
        return status.isFinalForPolling
    }
}

extension PaymentAttempt.FailureDetails {
    var description: String {
        let code = details?.originalResponseCode ?? self.code
        let message = details?.originalResponseMessage ?? self.message
        return "\(code)\n\(message)"
    }
}

extension PaymentAttempt.Status {
    var isFinalForPolling: Bool {
        switch self {
        case .authorized, .captureRequested, .expired, .cancelled, .failed, .settled, .paid:
            return true
        case .unknown(let value) where value == "REQUESTED_CAPTURE":
            return true
        default:
            return false
        }
    }

    var pollingDescription: String {
        switch self {
        case .authorized, .captureRequested, .settled, .paid:
            return "SUCCEED"
        case .unknown(let value) where value == "REQUESTED_CAPTURE":
            return "SUCCEED"
        case .unknown(let value):
            return value
        default:
            return rawValue
        }
    }
}
