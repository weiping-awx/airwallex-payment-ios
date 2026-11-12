//
//  ThreeDSActionProvider.swift
//  AirwallexPayment
//
//  Created by Weiping Li on 8/9/26.
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
#if canImport(AirwallexCoreSwift)
import AirwallexCoreSwift
#endif
import UIKit

/// Handles the card 3DS next-action flow: presents the hosted proxy page, reads the
/// return URL, then retrieves the finalised PaymentIntent.
final class ThreeDSActionProvider: ActionProvider {
    /// Test seam so unit tests can stub intent retrieval without hitting the network.
    var retrieveIntentOverride: (() async -> PaymentResult)?
    private let context: PaymentContext

    init(context: PaymentContext) {
        self.context = context
    }

    func handleNextAction(_ nextAction: NextAction) async -> PaymentResult {
        guard let urlString = nextAction.url, !urlString.isEmpty, let url = URL(string: urlString)?.appendingThemeColorQuery() else {
            return .failure(
                NSError(
                    domain: AWXSDKErrorDomain,
                    code: AWXSDKErrorCode.internalError.rawValue,
                    userInfo: [NSLocalizedDescriptionKey: "Missing 3DS redirect URL."]
                )
            )
        }
        let (returnURL, error) = await present3DSFlow(url: url)
        return await handleReturnURL(returnURL, error: error)
    }

    func present3DSFlow(url: URL) async -> (String?, Error?) {
        guard let host = context.presentingViewController else {
            return (
                nil,
                NSError(
                    domain: AWXSDKErrorDomain,
                    code: AWXSDKErrorCode.internalError.rawValue,
                    userInfo: [NSLocalizedDescriptionKey: "Missing host view controller."]
                )
            )
        }
        return await withCheckedContinuation { continuation in
            let webViewController = ThreeDSViewController(url: url, returnURLPrefix: URLStrings.threeDSReturnURL) { returnURL, error in
                continuation.resume(returning: (returnURL, error))
            }
            host.present(UINavigationController(rootViewController: webViewController), animated: true)
        }
    }

    /// Handles the return URL the hosted 3DS page redirects to once authentication finishes.
    func handleReturnURL(_ returnURL: String?, error: Error?) async -> PaymentResult {
        if let error {
            let nsError = error as NSError
            if nsError.domain == AWXSDKErrorDomain, nsError.code == AWXSDKErrorCode.userCancelled.rawValue {
                return .cancel
            }
            return .failure(error)
        }

        // The proxy page appends an error_code / error_message (or error / message) to the
        // return URL when authentication or authorization fails; otherwise it is a success.
        let components = URLComponents(string: returnURL ?? "")
        var errorCode: String?
        var errorMessage: String?
        for item in components?.queryItems ?? [] {
            switch item.name {
            case "error_code", "error":
                errorCode = item.value
            case "error_message", "message":
                errorMessage = item.value
            default:
                break
            }
        }

        if let errorCode, !errorCode.isEmpty {
            let message = (errorMessage?.isEmpty == false) ? errorMessage! : errorCode
            return .failure(
                NSError(
                    domain: AWXSDKErrorDomain,
                    code: AWXSDKErrorCode.internalError.rawValue,
                    userInfo: [NSLocalizedDescriptionKey: message]
                )
            )
        }
        return await retrieveIntent()
    }

    /// Fetches the consent id after 3DS. Checkout sessions use the payer session; payment intents use the intent API.
    func retrieveIntent() async -> PaymentResult {
        if let retrieveIntentOverride {
            return await retrieveIntentOverride()
        }
        do {
            if context.session.isCheckoutSession {
                let response = try await context.apiClient.retrieveCheckoutSession()
                return .success(consentId: response.consentId)
            }
            let request = RetrievePaymentIntentRequest(intentId: context.session.paymentIntentId ?? "")
            let intent = try await context.apiClient.retrievePaymentIntent(request)
            return .success(consentId: intent.consentId)
        } catch {
            return .failure(error)
        }
    }
}

extension URL {
    func appendingThemeColorQuery() -> URL {
        guard var components = URLComponents(url: self, resolvingAgainstBaseURL: false) else {
            return self
        }
        var queryItems = components.queryItems ?? []
        queryItems.append(URLQueryItem(name: "color", value: UIColor.awxColor(.theme).toHex()))
        components.queryItems = queryItems
        return components.url ?? self
    }
}
