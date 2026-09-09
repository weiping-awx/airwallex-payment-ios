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
import UIKit

/// Handles the card 3DS next-action flow: presents the hosted proxy page, reads the
/// return URL, then retrieves the finalised PaymentIntent.
///
/// The ObjC runtime name must stay `AWX3DSActionProvider` so
/// `NSClassFromString(@"AWX3DSActionProvider")` in `ClassToHandleNextActionForType`
/// (`AWXConstants.m`) can still discover and instantiate this class.
@objc(AWX3DSActionProvider)
@objcMembers
class ThreeDSActionProvider: AWXDefaultActionProvider {
    var apiClient = AWXAPIClient(configuration: .shared())

    override func handle(_ nextAction: AWXConfirmPaymentNextAction) {
        delegate?.providerDidStartRequest(self)
        debugLog("Delegate: \(String(describing: delegate.map { type(of: $0) })), providerDidStartRequest:")
        present3DSFlow(with: nextAction)
    }

    func present3DSFlow(with nextAction: AWXConfirmPaymentNextAction) {
        guard let urlString = nextAction.url, !urlString.isEmpty, let url = URL(string: urlString)?.appendingThemeColorQuery() else {
            complete(
                with: nil,
                error: NSError(
                    domain: AWXSDKErrorDomain,
                    code: AWXSDKErrorCode.internalError.rawValue,
                    userInfo: [NSLocalizedDescriptionKey: "Missing 3DS redirect URL."]
                )
            )
            return
        }

        let webViewController = ThreeDSViewController(url: url, returnURLPrefix: AWXThreeDSReturnURL) { [weak self] returnURL, error in
            self?.handleReturnURL(returnURL, error: error)
        }
        present(UINavigationController(rootViewController: webViewController))
    }

    /// Handles the return URL the hosted 3DS page redirects to once authentication finishes.
    func handleReturnURL(_ returnURL: String?, error: Error?) {
        if let error {
            let nsError = error as NSError
            if nsError.domain == AWXSDKErrorDomain, nsError.code == AWXSDKErrorCode.userCancelled.rawValue {
                delegate?.provider(self, didCompleteWith: .cancel, error: nil)
            } else {
                complete(with: nil, error: error)
            }
            return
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
            complete(
                with: nil,
                error: NSError(
                    domain: AWXSDKErrorDomain,
                    code: AWXSDKErrorCode.internalError.rawValue,
                    userInfo: [NSLocalizedDescriptionKey: message]
                )
            )
            return
        }

        retrieveIntent()
    }

    /// Fetches the finalised PaymentIntent so the provider can report the terminal status.
    func retrieveIntent() {
        let request = RetrieveConfirmIntentRequest()
        request.intentId = session.paymentIntentId() ?? ""
        apiClient.send(request) { [weak self] response, error in
            guard let self else { return }
            if let error {
                self.complete(with: nil, error: error)
                return
            }
            self.complete(with: response as? AWXConfirmPaymentIntentResponse, error: nil)
        }
    }

    private func present(_ controller: UIViewController) {
        if let host = delegate?.hostViewController?() {
            host.present(controller, animated: true)
        } else {
            delegate?.provider?(self, shouldPresent: controller, forceToDismiss: false, withAnimation: true)
        }
    }
}

/// GET /payment_intents/{id} parsed as `AWXConfirmPaymentIntentResponse` so the
/// result flows back through the existing provider completion path.
private final class RetrieveConfirmIntentRequest: AWXRetrievePaymentIntentRequest {
    override func responseClass() -> AnyClass {
        AWXConfirmPaymentIntentResponse.self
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
