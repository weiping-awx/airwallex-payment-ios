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

    override class func canHandle(_ session: any AWXSession, paymentMethod: AWXPaymentMethodType) -> Bool {
        guard let session = session as? Session else {
            return false
        }
        do {
            try validate(name: paymentMethod.name, paymentMethodType: paymentMethod, session: session)
            return true
        } catch {
            return false
        }
    }

    func confirmPaymentIntent(with name: String, additionalInfo: [String: String]?) async {
        let method = AWXPaymentMethod()
        method.type = name
        if let additionalInfo {
            method.additionalParams = additionalInfo
        }
        await confirmPayment(with: method)
    }

    func confirmPaymentIntent(with paymentMethod: AWXPaymentMethod) async {
        await confirmPayment(with: paymentMethod)
    }

    let useNewConsentFlow = false

    func confirmPayment(with method: AWXPaymentMethod) async {
        do {
            try validate(name: method.type)
            applyFlowMetadata(to: method)
            if let consentOptions = unifiedSession.paymentConsentOptions {
                if useNewConsentFlow {
                    let request = try await createConfirmIntentRequest(method: method, consent: nil, consentOptions: consentOptions)
                    await confirmIntent(request)
                } else {
                    try await createAndVerifyConsent(method: method, consentOptions: consentOptions)
                }
            } else {
                let request = try await createConfirmIntentRequest(
                    method: method,
                    consent: nil,
                    consentOptions: nil
                )
                await confirmIntent(request)
            }
        } catch {
            await MainActor.run {
                delegate?.provider(self, didCompleteWith: .failure, error: error)
            }
        }
    }

    func createAndVerifyConsent(method: AWXPaymentMethod, consentOptions: PaymentConsentOptions) async throws {
        let createRequest = AWXCreatePaymentConsentRequest()
        createRequest.customerId = unifiedSession.customerId
        createRequest.nextTriggerByType = consentOptions.nextTriggeredBy
        createRequest.merchantTriggerReason = consentOptions.merchantTriggerReason
        let createResponse = try await createConsent(createRequest)

        let verifyRequest = AWXVerifyPaymentConsentRequest()
        verifyRequest.paymentMethod = method
        verifyRequest.consent = createResponse.consent
        verifyRequest.device = AWXDevice.withRiskSessionId()
        verifyRequest.currency = unifiedSession.currency
        verifyRequest.returnURL = unifiedSession.returnURL
        await verifyConsent(verifyRequest)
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

    func validate(name: String) throws {
        try LPMProvider.validate(name: name, paymentMethodType: paymentMethodType, session: unifiedSession)
    }

    func applyFlowMetadata(to method: AWXPaymentMethod) {
        method.appendAdditionalParams([
            "flow": AWXPaymentMethodFlow.app.rawValue,
            "os_type": "ios"
        ])
    }
}
