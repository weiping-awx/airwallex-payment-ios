//
//  PaymentMethodOptions.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import Foundation

/// Options for Payment Method.
public struct PaymentMethodOptions: Codable, Equatable, Sendable {
    /// The Payment Method options for card.
    public struct CardOptions: Codable, Equatable, Sendable {
        /// Specifies whether the funds should be requested automatically after the payment is authorized. Default to `true`. Set it to `false` if you want to capture the funds sometimes later.
        public let autoCapture: Bool

        public init(autoCapture: Bool) {
            self.autoCapture = autoCapture
        }
    }

    /// Specifies whether the funds should be requested automatically after the payment is authorized (present on `RequestCheckoutResponse.Configuration`).
    public let autoCapture: Bool?
    /// The Payment Method options for card.
    public let card: CardOptions?

    public init(autoCapture: Bool? = nil, card: CardOptions? = nil) {
        self.autoCapture = autoCapture
        self.card = card
    }
}
