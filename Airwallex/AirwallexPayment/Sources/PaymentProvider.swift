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
@_exported import AirwallexCoreSwift
#endif

protocol PaymentProvider: AnyObject {
    var context: PaymentContext { get }
}

extension PaymentProvider {

    var session: Session { context.session }
    var apiClient: any APIClientProtocol { context.apiClient }

    /// Creates a request to confirm a payment intent or checkout session with the provided payment method and consent information.
    /// - Parameters:
    ///   - method: The payment method to use for confirming the payment.
    ///   - consent: The payment consent information. Optional.
    ///   - consentOptions: The associated PaymentConsent to set up along with the PaymentIntent. Optional
    /// - Returns: request object
    /// - Throws: An error if the payment intent cannot be ensured
    @MainActor func createConfirmIntentRequest(method: AWXPaymentMethod,
                                               consent: AWXPaymentConsent?,
                                               consentOptions: PaymentConsentOptions?) async throws -> ConfirmPaymentRequest {
        let request = ConfirmPaymentRequest()
        if session.isCheckoutSession {
            request.customerId = session.customerId
        } else {
            let intent = try await context.ensurePaymentIntent()
            request.paymentIntentId = intent.id
            request.customerId = intent.customerId
        }
        request.paymentMethod = PaymentMethod(method)
        request.paymentConsent = consent.map(PaymentConsent.init)
        request.device = .withRiskSessionId()
        request.consentOptions = consentOptions.map {
            resolvedConsentOptions($0, for: method)
        }
        if [PaymentMethodKeys.card, PaymentMethodKeys.applePay].contains(method.type) {
            request.returnURL = URLStrings.threeDSReturnURL
        } else {
            request.returnURL = session.returnURL
        }
        request.options = createPaymentMethodOptions(method)
        return request
    }

    /// Resolves a confirm or verify response into a terminal result, including any next action.
    @MainActor
    func handlePaymentResponse(_ response: (any PaymentResultResponse)?, error: Error?) async -> PaymentResult {
        if let error {
            return .failure(error)
        }
        if let nextAction = response?.nextAction {
            let handler = ActionProviderFactory.make(for: nextAction, context: context)
            let result = await handler.handleNextAction(nextAction)
            if case .success(let consentId) = result {
                return .success(consentId: consentId ?? response?.consentId)
            }
            return result
        }
        return .success(consentId: response?.consentId)
    }

    func createPaymentMethodOptions(_ paymentMethod: AWXPaymentMethod) -> PaymentMethodOptions? {
        guard [PaymentMethodKeys.applePay, PaymentMethodKeys.card].contains(paymentMethod.type) else {
            return nil
        }
        // API version 2024-06-14+ (effortless 3DS): the three_ds node is no longer sent in
        // the confirm request. The return URL is provided at the top level (request.returnURL)
        // and the backend drives the 3DS redirect/challenge itself.
        return PaymentMethodOptions(card: .init(autoCapture: session.autoCapture))
    }

    /// Card and Apple Pay keep the caller-supplied trigger. LPM consents are always merchant-triggered,
    /// matching Checkout UI and the Android SDK.
    func resolvedConsentOptions(_ options: PaymentConsentOptions, for method: AWXPaymentMethod) -> PaymentConsentOptions {
        if [PaymentMethodKeys.card, PaymentMethodKeys.applePay].contains(method.type) || options.nextTriggeredBy == .merchant {
            return options
        }
        return PaymentConsentOptions(
            nextTriggeredBy: .merchant,
            merchantTriggerReason: options.merchantTriggerReason,
            termsOfUse: options.termsOfUse
        )
    }
}
