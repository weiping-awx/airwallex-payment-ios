//
//  SDKMode+Extensions.swift
//  Examples
//
//  Created by Weiping Li on 2025/2/13.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import Airwallex
import Foundation

extension SDKMode {
    /// PA API host used by the example app. The SDK sends payment requests to this host and checkout payer requests to the checkout host.
    var defaultBaseURL: URL {
        switch self {
        case .staging:
            URL(string: "https://api-staging.airwallex.com/")!
        case .production:
            URL(string: "https://api.airwallex.com/")!
        case .preview:
            URL(string: "https://api.sandbox.airwallex.com/")!
        }
    }

    var displayName: String {
        switch self {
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
        default:
            return rawValue.uppercased()
        }
    }
}
