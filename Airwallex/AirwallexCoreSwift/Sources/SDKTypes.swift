//
//  SDKTypes.swift
//  Airwallex
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// Airwallex environment used to resolve the API host.
public enum AirwallexSDKMode: String {
    case demo
    case staging
    case production
    case preview
}

/// Billing fields the card form collects.
public struct RequiredBillingContactFields: OptionSet {
    public let rawValue: UInt

    public init(rawValue: UInt) {
        self.rawValue = rawValue
    }

    public static let name = RequiredBillingContactFields(rawValue: 1 << 0)
    public static let email = RequiredBillingContactFields(rawValue: 1 << 1)
    public static let phone = RequiredBillingContactFields(rawValue: 1 << 2)
    public static let address = RequiredBillingContactFields(rawValue: 1 << 3)
    public static let countryCode = RequiredBillingContactFields(rawValue: 1 << 4)
}
