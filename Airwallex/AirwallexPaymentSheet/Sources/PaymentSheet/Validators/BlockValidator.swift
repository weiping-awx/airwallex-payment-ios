//
//  BlockValidator.swift
//  Airwallex
//
//  Created by Weiping Li on 2025/3/7.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import Foundation
#if canImport(AirwallexPayment)
import AirwallexCore
#endif

struct BlockValidator: UserInputValidator {

    let block: (String?) throws(AirwallexError) -> Void

    func validateUserInput(_ text: String?) throws(AirwallexError) {
        try block(text)
    }
}
