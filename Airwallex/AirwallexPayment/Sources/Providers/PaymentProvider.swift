//
//  PaymentProvider.swift
//  AirwallexPayment
//
//  Created by Weiping Li on 18/8/25.
//  Copyright © 2025 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
@_exported import AirwallexCore
#endif

protocol PaymentProvider: AnyObject {
    var context: PaymentContext { get }
}

extension PaymentProvider {

    var session: Session { context.session }
    var apiClient: any InternalAPIClientProtocol { context.internalAPIClient }

    /// Creates a request to confirm a payment intent or checkout session with the provided payment method and consent information.
    /// - Parameters:
    ///   - method: The payment method to use for confirming the payment.
    ///   - consentId: The existing payment consent identifier. Optional.
    ///   - consentOptions: The associated PaymentConsent to set up along with the PaymentIntent. Optional
    /// - Returns: request object
    /// - Throws: An error if the payment intent cannot be ensured
    @MainActor func createConfirmIntentRequest(
        method: PaymentMethod,
        consentId: String?,
        consentOptions: PaymentConsentOptions?
    ) async throws(AirwallexError) -> ConfirmPaymentRequest {
        let target: ConfirmPaymentRequest.Target
        let customerId: String?
        if session.isCheckoutSession {
            target = .checkoutSession
            customerId = session.customerId
        } else {
            let intent = try await context.ensurePaymentIntent()
            target = .paymentIntent(id: intent.id)
            customerId = intent.customerId
        }
        let returnUrl = [PaymentMethodKeys.card, PaymentMethodKeys.applePay].contains(method.type)
            ? URLStrings.threeDSReturnURL
            : session.returnURL
        return ConfirmPaymentRequest(
            target: target,
            customerId: customerId,
            paymentConsentId: consentId,
            paymentMethod: method,
            paymentMethodOptions: createPaymentMethodOptions(method),
            returnUrl: returnUrl,
            deviceData: .withRiskSessionId(),
            paymentConsent: consentOptions.map {
                resolvedConsentOptions($0, for: method)
            }
        )
    }

    /// Resolves a confirm or verify response into a terminal result, including any next action.
    @MainActor
    func handlePaymentResponse(_ response: (any PaymentResultResponse)?, error: AirwallexError?) async -> PaymentResult {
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

    func createPaymentMethodOptions(_ paymentMethod: PaymentMethod) -> PaymentMethodOptions? {
        guard [PaymentMethodKeys.applePay, PaymentMethodKeys.card].contains(paymentMethod.type) else {
            return nil
        }
        // API version 2024-06-14+ (effortless 3DS): the three_ds node is no longer sent in
        // the confirm request. The return URL is provided at the top level (request.returnURL)
        // and the backend drives the 3DS redirect/challenge itself.
        return PaymentMethodOptions(card: .init(autoCapture: session.autoCapture))
    }

    /// Card and Apple Pay keep the caller-supplied trigger. LPM consents are always merchant-triggered
    /// and non-omittable, matching Checkout UI and the Android SDK.
    func resolvedConsentOptions(_ options: PaymentConsentOptions, for method: PaymentMethod) -> PaymentConsentOptions {
        if [PaymentMethodKeys.card, PaymentMethodKeys.applePay].contains(method.type) {
            return options
        }
        // We force nextTriggeredBy to .merchant for LPM, and we don’t want this consent option omitted during confirmation.
        return PaymentConsentOptions(
            nextTriggeredBy: .merchant,
            isOmittable: false,
            merchantTriggerReason: options.merchantTriggerReason,
            termsOfUse: options.termsOfUse
        )
    }
}
