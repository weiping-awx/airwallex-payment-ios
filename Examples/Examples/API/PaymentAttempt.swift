//
//  PaymentAttempt.swift
//  Examples
//
//  Created by Weiping Li on 11/12/25.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import Airwallex
import Foundation

extension PaymentAttempt.FailureDetails {
    var description: String {
        let code = details?.originalResponseCode ?? self.code
        let message = details?.originalResponseMessage ?? self.message
        return "\(code)\n\(message)"
    }
}
