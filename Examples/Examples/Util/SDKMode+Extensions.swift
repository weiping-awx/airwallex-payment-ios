//
//  SDKMode+Extensions.swift
//  Examples
//
//  Created by Weiping Li on 2025/2/13.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import Airwallex

extension SDKMode {
    var displayName: String {
        switch self {
        case .demo:
            return "Demo"
        case .staging:
            return "Staging"
        case .production:
            return "Production"
        case .preview:
            return "Preview"
        }
    }
}

extension NextTriggerBy {
    var displayName: String {
        switch self {
        case .customer:
            return "Customer"
        case .merchant:
            return "Merchant"
        case .unknown(let value):
            return value.uppercased()
        }
    }
}
