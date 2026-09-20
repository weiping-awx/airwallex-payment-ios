//
//  PaymentProvider.swift
//  AirwallexPayment
//
//  Created by Weiping Li on 18/8/25.
//  Copyright © 2025 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
#if canImport(AirwallexCoreSwift)
import AirwallexCoreSwift
#endif
import UIKit

protocol PaymentProviderDelegate: AnyObject {
    func providerDidStartRequest(_ provider: PaymentProvider)
    func providerDidEndRequest(_ provider: PaymentProvider)
    func provider(_ provider: PaymentProvider, didInitializePaymentIntentId paymentIntentId: String)
    func provider(_ provider: PaymentProvider, didCompleteWith status: AirwallexPaymentStatus, error: Error?)
    func hostViewController() -> UIViewController?
    func provider(_ provider: PaymentProvider, didCompleteWithPaymentConsentId paymentConsentId: String)
}

extension PaymentProviderDelegate {
    func hostViewController() -> UIViewController? { nil }
    func provider(_ provider: PaymentProvider, didCompleteWithPaymentConsentId paymentConsentId: String) {}
}

class PaymentProvider: NSObject {

    weak var delegate: (any PaymentProviderDelegate)?
    let session: Session
    let apiClient: AWXAPIClient

    init(delegate: any PaymentProviderDelegate,
         session: Session,
         apiClient: AWXAPIClient = AWXAPIClient(configuration: .shared())) {
        self.delegate = delegate
        self.session = session
        self.apiClient = apiClient
        super.init()
    }

    /// Confirms a payment intent by sending a request with the provided payment method and consent information.
    /// - Parameters:
    ///   - method: The payment method to use for confirming the intent.
    ///   - consent: The payment consent information. Optional.
    ///   - consentOptions: The associated PaymentConsent to set up along with the PaymentIntent. Optional
    /// - Returns: request object
    /// - Throws: An error if the payment intent cannot be ensured
    @MainActor func createConfirmIntentRequest(method: AWXPaymentMethod,
                                               consent: AWXPaymentConsent?,
                                               consentOptions: PaymentConsentOptions?) async throws -> AWXConfirmPaymentIntentRequest {
        defer {
            self.delegate?.providerDidEndRequest(self)
        }
        self.delegate?.providerDidStartRequest(self)
        // Ensure payment intent exists
        let intent = try await session.ensurePaymentIntent()
        let request = AWXConfirmPaymentIntentRequest()
        request.intentId = intent.id
        request.customerId = intent.customerId
        request.paymentMethod = method
        request.paymentConsent = consent
        request.device = AWXDevice.withRiskSessionId()
        request.consentOptions = consentOptions?.encodeToJSON()
        if [AWXCardKey, AWXApplePayKey].contains(method.type) {
            request.returnURL = AWXThreeDSReturnURL
        } else {
            request.returnURL = session.returnURL
        }
        request.options = createPaymentMethodOptions(method)
        return request
    }

    @MainActor func confirmIntent(_ request: AWXConfirmPaymentIntentRequest) async {
        do {
            self.delegate?.providerDidStartRequest(self)
            let response: AWXConfirmPaymentIntentResponse = try await apiClient.sendRequest(request)
            handleRequestComplete(response, error: nil)
        } catch {
            handleRequestComplete(nil, error: error)
        }
    }

    @MainActor func createConsent(_ request: AWXCreatePaymentConsentRequest) async throws -> AWXCreatePaymentConsentResponse {
        defer {
            self.delegate?.providerDidEndRequest(self)
        }
        self.delegate?.providerDidStartRequest(self)
        return try await apiClient.sendRequest(request)
    }

    @MainActor func verifyConsent(_ request: AWXVerifyPaymentConsentRequest) async {
        do {
            self.delegate?.providerDidStartRequest(self)
            let response: AWXVerifyPaymentConsentResponse = try await apiClient.sendRequest(request)
            if !response.initialPaymentIntentId.isEmpty {
                delegate?.provider(self, didInitializePaymentIntentId: response.initialPaymentIntentId)
            }
            handleRequestComplete(response, error: nil)
        } catch {
            handleRequestComplete(nil, error: error)
        }
    }
}

extension PaymentProvider {
    func handleRequestComplete(_ response: (any PaymentResultResponse)?, error: Error?) {
        delegate?.providerDidEndRequest(self)
        if let error {
            delegate?.provider(self, didCompleteWith: .failure, error: error)
            return
        }
        if let nextAction = response?.nextAction {
            delegate?.providerDidStartRequest(self)
            Task { @MainActor [weak self] in
                guard let self else { return }
                let context = ActionContext(
                    session: self.session,
                    hostViewController: self.delegate?.hostViewController()
                )
                let handler = ActionProviderFactory.make(for: nextAction, context: context)
                let result = await handler.handleNextAction(nextAction)
                self.completePayment(with: result, fallbackConsentId: response?.consentId)
            }
            return
        }
        completePayment(with: .success(paymentConsentId: response?.consentId))
    }

    private func completePayment(with result: ActionResult, fallbackConsentId: String? = nil) {
        if result.status == .success, let consentId = result.paymentConsentId ?? fallbackConsentId {
            delegate?.provider(self, didCompleteWithPaymentConsentId: consentId)
        }
        delegate?.provider(self, didCompleteWith: result.status, error: result.error)
    }

    func createPaymentMethodOptions(_ paymentMethod: AWXPaymentMethod) -> AWXPaymentMethodOptions? {
        guard [AWXApplePayKey, AWXCardKey].contains(paymentMethod.type) else {
            return nil
        }
        let cardOptions = AWXCardOptions()
        cardOptions.autoCapture = session.autoCapture
        // API version 2024-06-14+ (effortless 3DS): the three_ds node is no longer sent in
        // the confirm request. The return URL is provided at the top level (request.returnURL)
        // and the backend drives the 3DS redirect/challenge itself.

        let options = AWXPaymentMethodOptions()
        options.cardOptions = cardOptions
        return options
    }
}
