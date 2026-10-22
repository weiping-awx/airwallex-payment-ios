//
//  AirwallexSDKMode+Extensions.swift
//  Examples
//
//  Created by Weiping Li on 2025/2/13.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import Airwallex

extension AirwallexSDKMode {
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

extension AirwallexNextTriggerByType {
    var displayName: String {
        switch self {
        case .customerType:
            return "Customer"
        case .merchantType:
            return "Merchant"
        }
    }
}
