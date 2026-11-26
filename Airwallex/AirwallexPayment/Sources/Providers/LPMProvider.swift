//
//  LPMProvider.swift
//  AirwallexPayment
//
//  Created by Weiping Li on 11/9/26.
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
import Foundation

class LPMProvider: PaymentProvider {

    let context: PaymentContext

    init(context: PaymentContext) {
        self.context = context
    }

    class func canHandle(_ session: Session, paymentMethod: PaymentMethodTypeConfig) -> Bool {
        do {
            try validate(name: paymentMethod.name, paymentMethodType: paymentMethod, session: session)
            return true
        } catch {
            return false
        }
    }

    func confirmPaymentIntent(with name: String, additionalInfo: [String: String]?) async -> PaymentResult {
        let method = PaymentMethod(
            type: name,
            additionalParams: additionalInfo
        )
        return await confirmPayment(with: method)
    }

    func confirmPaymentIntent(with paymentMethod: PaymentMethod) async -> PaymentResult {
        await confirmPayment(with: paymentMethod)
    }

    func confirmPayment(with method: PaymentMethod) async -> PaymentResult {
        do {
            try LPMProvider.validate(name: method.type, paymentMethodType: nil, session: session)
            let method = applyingFlowMetadata(to: method)
            let request = try await createConfirmIntentRequest(
                method: method,
                consentId: nil,
                consentOptions: session.paymentConsentOptions
            )
            return await sendConfirm(request)
        } catch {
            return .failure(error)
        }
    }

    private func sendConfirm(_ request: ConfirmPaymentRequest) async -> PaymentResult {
        do {
            let response: any PaymentResultResponse
            if session.isCheckoutSession {
                let checkoutResponse = try await apiClient.confirmCheckoutSession(request)
                session.apply(checkoutResponse)
                response = checkoutResponse
            } else {
                response = try await apiClient.confirmPaymentIntent(request)
            }
            let actionResult = await handlePaymentResponse(response, error: nil)
            return actionResult
        } catch {
            return .failure(error)
        }
    }
}

extension LPMProvider {
    class func validate(
        name: String,
        paymentMethodType: PaymentMethodTypeConfig?,
        session: Session
    ) throws(AirwallexError) {
        if let paymentMethodType {
            guard paymentMethodType.name == name,
                  name != PaymentMethodKeys.card,
                  name != PaymentMethodKeys.applePay,
                  paymentMethodType.hasSchema else {
                let localizedString = "Invalid payment method name %@"
                let message = String(format: localizedString, name)
                throw AirwallexError(
                    code: .invalidPaymentMethod,
                    message: message
                )
            }
        }
        try session.validate()
    }

    func applyingFlowMetadata(to method: PaymentMethod) -> PaymentMethod {
        method.appendingAdditionalParams([
            "flow": PaymentMethodFlow.app.rawValue,
            "os_type": "ios"
        ])
    }
}
