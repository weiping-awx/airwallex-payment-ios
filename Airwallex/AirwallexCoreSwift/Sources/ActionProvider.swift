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
import UIKit

/// Handles a PaymentIntent `next_action` and returns the terminal result.
@MainActor
package protocol ActionProvider: AnyObject {
    init(context: PaymentContext)
    func handleNextAction(_ nextAction: AWXConfirmPaymentNextAction) async -> ActionResult
}

package enum ActionResult {
    case success(paymentConsentId: String?)
    case inProgress
    case cancel
    case failure(Error)

    package var status: AirwallexPaymentStatus {
        switch self {
        case .success:
            return .success
        case .inProgress:
            return .inProgress
        case .cancel:
            return .cancel
        case .failure:
            return .failure
        }
    }

    package var error: Error? {
        if case let .failure(error) = self {
            return error
        }
        return nil
    }

    package var paymentConsentId: String? {
        if case let .success(paymentConsentId) = self {
            return paymentConsentId.nilIfEmpty
        }
        return nil
    }
}

package struct PaymentContext {
    package let session: any AWXSession
    package let hostViewController: UIViewController?
    package let apiClient: AWXAPIClient

    package init(
        session: any AWXSession,
        hostViewController: UIViewController?,
        apiClient: AWXAPIClient = AWXAPIClient(configuration: .shared())
    ) {
        self.session = session
        self.hostViewController = hostViewController
        self.apiClient = apiClient
    }

    @MainActor
    package func dismissPresented(animated: Bool = true) {
        hostViewController?.presentedViewController?.dismiss(animated: animated)
    }
}

/// Fallback when `next_action.type` has no matching handler (or WeChat SDK is not linked).
package final class UnknownActionProvider: ActionProvider {
    package init(context _: PaymentContext) {}

    package func handleNextAction(_: AWXConfirmPaymentNextAction) async -> ActionResult {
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
package protocol PaymentResultResponse: AnyObject {
    var nextAction: AWXConfirmPaymentNextAction? { get }
    var consentId: String? { get }
}

extension AWXConfirmPaymentIntentResponse: PaymentResultResponse {
    package var consentId: String? { paymentConsentId.nilIfEmpty }
}

extension AWXGetPaymentIntentResponse: PaymentResultResponse {
    package var consentId: String? { paymentConsentId.nilIfEmpty }
}

extension AWXVerifyPaymentConsentResponse: PaymentResultResponse {
    package var consentId: String? { id.nilIfEmpty }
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
