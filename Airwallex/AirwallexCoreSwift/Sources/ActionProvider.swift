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
    func handleNextAction(_ nextAction: NextAction) async -> PaymentResult
}

/// Fallback when `next_action.type` has no matching handler (or WeChat SDK is not linked).
package final class UnknownActionProvider: ActionProvider {
    package init(context _: PaymentContext) {}

    package func handleNextAction(_: NextAction) async -> PaymentResult {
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
    var nextAction: NextAction? { get }
    var consentId: String? { get }
}

extension PaymentIntent: PaymentResultResponse {
    package var consentId: String? {
        let candidates = [paymentConsentId, latestPaymentAttempt?.paymentConsentId]
        return candidates.compactMap { $0 }.first { !$0.isEmpty }
    }
}
