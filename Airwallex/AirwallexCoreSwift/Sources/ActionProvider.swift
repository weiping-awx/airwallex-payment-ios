//
//  ActionProvider.swift
//  AirwallexCoreSwift
//
//  Created by Weiping Li on 15/9/26.
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif

/// Handles a PaymentIntent `next_action` and returns the terminal result.
@MainActor
package protocol ActionProvider: AnyObject {
    init(context: PaymentContext)
    func handleNextAction(_ nextAction: AWXConfirmPaymentNextAction) async -> PaymentResult
}

/// Fallback when `next_action.type` has no matching handler (or WeChat SDK is not linked).
package final class UnknownActionProvider: ActionProvider {
    package init(context _: PaymentContext) {}

    package func handleNextAction(_: AWXConfirmPaymentNextAction) async -> PaymentResult {
        .failure(
            NSError(
                domain: AWXSDKErrorDomain,
                code: AWXSDKErrorCode.internalError.rawValue,
                userInfo: [NSLocalizedDescriptionKey: "Unknown next action type."]
            )
        )
    }
}

/// API responses that can finish a payment (or hand off a `next_action`).
package protocol PaymentResultResponse {
    var nextAction: AWXConfirmPaymentNextAction? { get }
    var consentId: String? { get }
}

/// Bridges a decoded `PaymentIntent` to the Objective-C next-action handlers.
package struct PaymentIntentResult: PaymentResultResponse {
    private let intent: PaymentIntent

    package init(_ intent: PaymentIntent) {
        self.intent = intent
    }

    package var nextAction: AWXConfirmPaymentNextAction? {
        intent.nextAction?.confirmPaymentNextAction
    }

    package var consentId: String? {
        intent.paymentConsentId.nilIfEmpty
    }
}

private extension Optional where Wrapped == String {
    var nilIfEmpty: String? {
        guard let self, !self.isEmpty else { return nil }
        return self
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
