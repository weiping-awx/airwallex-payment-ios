//
//  CheckoutMode.swift
//  Examples
//
//  Created by Weiping Li on 20/5/25.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import Foundation

enum CheckoutMode: Int, CaseIterable {
    case oneOff
    case recurring
    case recurringWithIntent

    var localizedDescription: String {
        switch self {
        case .oneOff:
            return "One-off payment"
        case .recurring:
            return "Recurring"
        case .recurringWithIntent:
            return "Recurring with intent"
        }
    }
}

enum CheckoutSessionMode: String, CaseIterable, Encodable {
    case payment = "PAYMENT"
    case setup = "SETUP"
}

enum MethodSaveMode: String, CaseIterable, Encodable {
    case omitted = "Default (Omitted)"
    case disabled = "DISABLED"
    case collectConsent = "COLLECT_CONSENT"
    case enabled = "ENABLED"

    var supportsNextTrigger: Bool {
        self == .collectConsent || self == .enabled
    }
}

enum SubmitType: String, CaseIterable, Encodable {
    case pay
    case book
    case subscribe
    case save
}
