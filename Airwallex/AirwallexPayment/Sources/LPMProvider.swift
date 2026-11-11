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
#if canImport(AirwallexCoreSwift)
import AirwallexCoreSwift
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
        let method = AWXPaymentMethod()
        method.type = name
        if let additionalInfo {
            method.additionalParams = additionalInfo
        }
        return await confirmPayment(with: method)
    }

    func confirmPaymentIntent(with paymentMethod: AWXPaymentMethod) async -> PaymentResult {
        await confirmPayment(with: paymentMethod)
    }

    func confirmPayment(with method: AWXPaymentMethod) async -> PaymentResult {
        do {
            try LPMProvider.validate(name: method.type, paymentMethodType: nil, session: session)
            applyFlowMetadata(to: method)
            let request = try await createConfirmIntentRequest(
                method: method,
                consent: nil,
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
                response = PaymentIntentResult(try await apiClient.confirmPaymentIntent(request))
            }
            let actionResult = await handlePaymentResponse(response, error: nil)
            return actionResult
        } catch {
            return .failure(error)
        }
    }
}

extension LPMProvider {
    enum ValidationError: CustomNSError, LocalizedError {
        case invalidMethodType(String)
        case invalidSession(underlyingError: Error)

        static var errorDomain: String {
            AWXSDKErrorDomain
        }

        var errorUserInfo: [String: Any] {
            [NSLocalizedDescriptionKey: errorDescription]
        }

        var errorDescription: String {
            switch self {
            case .invalidMethodType(let message):
                return message
            case .invalidSession(underlyingError: let error):
                return error.localizedDescription
            }
        }
    }

    class func validate(name: String, paymentMethodType: PaymentMethodTypeConfig?, session: Session) throws {
        if let paymentMethodType {
            guard paymentMethodType.name == name,
                  name != PaymentMethodKeys.card,
                  name != PaymentMethodKeys.applePay,
                  paymentMethodType.hasSchema else {
                let localizedString = "Invalid payment method name %@"
                let message = String(format: localizedString, name)
                throw ValidationError.invalidMethodType(message)
            }
        }
        do {
            try session.validate()
        } catch {
            throw ValidationError.invalidSession(underlyingError: error)
        }
    }

    func applyFlowMetadata(to method: AWXPaymentMethod) {
        method.appendAdditionalParams([
            "flow": PaymentMethodFlow.app,
            "os_type": "ios"
        ])
    }
}
