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

    class func canHandle(_ session: Session, paymentMethod: AWXPaymentMethodType) -> Bool {
        do {
            try validate(name: paymentMethod.name, paymentMethodType: paymentMethod, session: session)
            return true
        } catch {
            return false
        }
    }

    func confirmPaymentIntent(with name: String, additionalInfo: [String: String]?) async -> AirwallexPaymentResult {
        let method = AWXPaymentMethod()
        method.type = name
        if let additionalInfo {
            method.additionalParams = additionalInfo
        }
        return await confirmPayment(with: method)
    }

    func confirmPaymentIntent(with paymentMethod: AWXPaymentMethod) async -> AirwallexPaymentResult {
        await confirmPayment(with: paymentMethod)
    }

    let useNewConsentFlow = false

    func confirmPayment(with method: AWXPaymentMethod) async -> AirwallexPaymentResult {
        do {
            try LPMProvider.validate(name: method.type, paymentMethodType: nil, session: session)
            applyFlowMetadata(to: method)
            if let consentOptions = session.paymentConsentOptions {
                if useNewConsentFlow {
                    let request = try await createConfirmIntentRequest(method: method, consent: nil, consentOptions: consentOptions)
                    return await sendConfirm(request)
                } else {
                    return try await createAndVerifyConsent(method: method, consentOptions: consentOptions)
                }
            } else {
                let request = try await createConfirmIntentRequest(
                    method: method,
                    consent: nil,
                    consentOptions: nil
                )
                return await sendConfirm(request)
            }
        } catch {
            return .failure(error)
        }
    }

    func createAndVerifyConsent(method: AWXPaymentMethod, consentOptions: PaymentConsentOptions) async throws -> AirwallexPaymentResult {
        let createRequest = AWXCreatePaymentConsentRequest()
        createRequest.customerId = session.customerId
        createRequest.nextTriggerByType = consentOptions.nextTriggeredBy
        createRequest.merchantTriggerReason = consentOptions.merchantTriggerReason
        let createResponse: AWXCreatePaymentConsentResponse = try await apiClient.sendRequest(createRequest)

        let verifyRequest = AWXVerifyPaymentConsentRequest()
        verifyRequest.paymentMethod = method
        verifyRequest.consent = createResponse.consent
        verifyRequest.device = AWXDevice.withRiskSessionId()
        verifyRequest.currency = session.currency
        verifyRequest.returnURL = session.returnURL
        return await sendVerify(verifyRequest)
    }

    private func sendConfirm(_ request: AWXConfirmPaymentIntentRequest) async -> AirwallexPaymentResult {
        do {
            let response: AWXConfirmPaymentIntentResponse = try await apiClient.sendRequest(request)
            let actionResult = await handlePaymentResponse(response, error: nil)
            return AirwallexPaymentResult(actionResult)
        } catch {
            return .failure(error)
        }
    }

    private func sendVerify(_ request: AWXVerifyPaymentConsentRequest) async -> AirwallexPaymentResult {
        do {
            let response: AWXVerifyPaymentConsentResponse = try await apiClient.sendRequest(request)
            if !response.initialPaymentIntentId.isEmpty {
                session.updateInitialPaymentIntentId(response.initialPaymentIntentId)
            }
            let actionResult = await handlePaymentResponse(response, error: nil)
            return AirwallexPaymentResult(actionResult)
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

    class func validate(name: String, paymentMethodType: AWXPaymentMethodType?, session: Session) throws {
        if let paymentMethodType {
            guard paymentMethodType.name == name,
                  name != AWXCardKey,
                  name != AWXApplePayKey,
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
            "flow": AWXPaymentMethodFlow.app.rawValue,
            "os_type": "ios"
        ])
    }
}
