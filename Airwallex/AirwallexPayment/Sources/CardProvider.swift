//
//  CardProvider.swift
//  AirwallexPayment
//
//  Created by Weiping Li on 20/8/25.
//  Copyright © 2025 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
#if canImport(AirwallexCoreSwift)
import AirwallexCoreSwift
#endif
import Foundation
import UIKit

final class CardProvider: PaymentProvider {

    let context: PaymentContext

    init(context: PaymentContext) {
        self.context = context
    }

    static func canHandle(_ session: Session, paymentMethod: PaymentMethodTypeConfig) -> Bool {
        do {
            try CardProvider.validateMethodTypeAndSession(paymentMethodType: paymentMethod, session: session)
            return true
        } catch {
            return false
        }
    }

    func confirmIntentWithCard(_ card: AWXCard,
                               billing: AWXPlaceDetails? = nil,
                               saveCard: Bool) async -> PaymentResult {
        do {
            try CardProvider.validate(card: card, session: session)
            SDKLogger.info("Start payment confirm. Type: Card")
            let method = AWXPaymentMethod()
            method.type = PaymentMethodKeys.card
            method.billing = billing
            method.card = card
            method.customerId = session.customerId

            let consentOptions = if saveCard, let customerId = session.customerId, !customerId.isEmpty {
                PaymentConsentOptions(nextTriggeredBy: .customer)
            } else {
                session.paymentConsentOptions
            }

            let request = try await createConfirmIntentRequest(
                method: method,
                consent: nil,
                consentOptions: consentOptions
            )
            return await sendConfirm(request)
        } catch {
            return .failure(error)
        }
    }

    /// Confirms a payment intent using an existing payment consent
    /// - Parameter consent: The payment consent to use for confirmation
    func confirmIntentWithConsent(_ consent: AWXPaymentConsent) async -> PaymentResult {
        do {
            try CardProvider.validate(consent: consent, session: session)
            let methodId = consent.paymentMethod?.id
            var cvc = consent.paymentMethod?.card?.cvc
            // Collect CVC if needed for PAN cards
            if let card = consent.paymentMethod?.card,
               card.numberType == "PAN" && (cvc ?? "").isEmpty {
                cvc = try await collectCVC(for: consent)
            }
            let request: ConfirmPaymentRequest
            if let methodId {
                if let options = session.paymentConsentOptions {
                    // Create consent & confirm payment with existing payment method
                    request = try await createPaymentRequestWithConsentCreation(
                        methodId: methodId,
                        cvc: cvc,
                        consentOptions: options
                    )
                } else if consent.isMITConsent {
                    // one-off transaction with MIT consent
                    request = try await createPaymentRequestWithConsentCreation(
                        methodId: methodId,
                        cvc: cvc,
                        consentOptions: PaymentConsentOptions(nextTriggeredBy: .customer)
                    )
                } else {
                    // one-off transaction with CIT consent
                    request = try await createPaymentRequestWithExistingConsent(consentId: consent.id, cvc: cvc)
                }
            } else {
                // treated as one-off transaction like before, and payment consent options will be ignored
                request = try await createPaymentRequestWithExistingConsent(consentId: consent.id, cvc: cvc)
            }
            return await sendConfirm(request)
        } catch {
            if error is CancellationError {
                return .cancel
            }
            return .failure(error)
        }
    }

    func confirmIntentWithConsent(_ consentId: String, requiresCVC: Bool = false) async -> PaymentResult {
        do {
            try CardProvider.validate(consentId: consentId, session: session)
            var cvc: String?
            if requiresCVC {
                cvc = try await collectCVC()
            }
            let request = try await createPaymentRequestWithExistingConsent(consentId: consentId, cvc: cvc)
            return await sendConfirm(request)
        } catch {
            if error is CancellationError {
                return .cancel
            }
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
    
    /// Collects CVC for a card that requires it
    /// - Parameters:
    ///   - card: The card to collect CVC for
    ///   - consent: The associated payment consent
    @MainActor private func collectCVC(for consent: AWXPaymentConsent? = nil) async throws -> String {
        guard let hostVC = context.presentingViewController else {
            throw "Host view controller not found".asError()
        }
        
        let cvc: String = try await withCheckedThrowingContinuation { continuation in
            let controller = CardCVCViewController(
                card: consent?.paymentMethod?.card,
                totalAmountText: session.totalAmountText,
                language: session.resolvedPaymentLanguage
            ) { cvc, cancelled in
                if cancelled {
                    continuation.resume(throwing: CancellationError())
                } else {
                    continuation.resume(returning: cvc)
                }
            }
            let nav = UINavigationController(rootViewController: controller)
            nav.isModalInPresentation = true
            hostVC.present(nav, animated: true)
        }
        
        return cvc
    }
}

extension CardProvider {
    
    func createPaymentRequestWithExistingConsent(consentId: String, cvc: String?) async throws -> ConfirmPaymentRequest {
        let consent = AWXPaymentConsent()
        consent.id = consentId
        let method = AWXPaymentMethod()
        method.type = PaymentMethodKeys.card
        if let cvc {
            method.card = AWXCard()
            method.card?.cvc = cvc
        }
        return try await createConfirmIntentRequest(method: method, consent: consent, consentOptions: nil)
    }

    func createPaymentRequestWithConsentCreation(methodId: String?, cvc: String?, consentOptions: PaymentConsentOptions) async throws -> ConfirmPaymentRequest {
        let method = AWXPaymentMethod()
        method.id = methodId
        method.type = PaymentMethodKeys.card
        if let cvc {
            method.card = AWXCard()
            method.card?.cvc = cvc
        }
        return try await createConfirmIntentRequest(method: method, consent: nil, consentOptions: consentOptions)
    }

}

// MARK: - Validation

extension CardProvider {

    enum ValidationError: CustomNSError, LocalizedError {
        case invalidMethodType(String)
        case invalidSession(underlyingError: Error)
        case invalidCardSchemes(String)
        case invalidCardInfo(underlyingError: Error)
        case invalidBillingInfo(String)
        case invalidConsent(String)

        // CustomNSError - for objc
        static var errorDomain: String {
            AWXSDKErrorDomain
        }

        var errorUserInfo: [String: Any] {
            [NSLocalizedDescriptionKey: errorDescription]
        }

        // LocalizedError - for error.localizedDescription
        var errorDescription: String {
            switch self {
            case .invalidMethodType(let message):
                return message
            case .invalidSession(underlyingError: let error):
                return error.localizedDescription
            case .invalidCardSchemes(let message):
                return message
            case .invalidCardInfo(underlyingError: let error):
                return error.localizedDescription
            case .invalidBillingInfo(let message):
                return message
            case .invalidConsent(let message):
                return message
            }
        }
    }

    static func validate(card: AWXCard, session: Session) throws {
        try validateMethodTypeAndSession(paymentMethodType: nil, session: session)
        do {
            // Merchant card schemes and billing fields are enforced by the payment sheet.
            // Low-level API integration has no method type; an unsupported scheme fails on the server.
            try AWXCardValidator.validate(
                card: card,
                nameRequired: false,
                supportedSchemes: AWXCardBrand.allAvailable.map(\.rawValue),
                language: session.resolvedPaymentLanguage
            )
        } catch {
            throw ValidationError.invalidCardInfo(underlyingError: error)
        }
    }

    static func validate(consent: AWXPaymentConsent, session: Session) throws {
        try validateMethodTypeAndSession(paymentMethodType: nil, session: session)
        guard !consent.id.isEmpty else {
            throw ValidationError.invalidConsent(
                "Consent ID required"
            )
        }
        if session.paymentConsentOptions != nil {
            guard consent.paymentMethod?.id != nil else {
                throw ValidationError.invalidConsent("method id required for recurring transactoin with consent")
            }
        }
    }

    static func validate(consentId: String, session: Session) throws {
        try validateMethodTypeAndSession(paymentMethodType: nil, session: session)
        guard session.transactionMode == TransactionMode.oneOff else {
            throw ValidationError.invalidSession(
                underlyingError: "transaction mode should be one-off for consent payment with consent Id".asError()
            )
        }
        guard !consentId.isEmpty else {
            throw ValidationError.invalidConsent(
                "Consent ID required"
            )
        }
    }

    static func validateMethodTypeAndSession(paymentMethodType: PaymentMethodTypeConfig?, session: Session) throws {
        if let methodType = paymentMethodType {
            guard methodType.name == PaymentMethodKeys.card else {
                let localizedString = "Invalid payment method name %@ for card payment"
                let message = String(format: localizedString, methodType.name)
                throw ValidationError.invalidMethodType(message)
            }
            let schemes = cardSchemeNames(for: methodType, session: session)
            guard !schemes.isEmpty else {
                throw ValidationError.invalidCardSchemes(
                    "No valid card schemes for payment"
                )
            }

            let allAvailable = Set(AWXCardBrand.allAvailable.map { $0.rawValue })
            for name in schemes {
                guard allAvailable.contains(name) else {
                    let localizedString = "Card scheme %@ not support for payment"
                    let message = String(format: localizedString, name)
                    throw ValidationError.invalidCardSchemes(message)
                }
            }
        }
        do {
            try session.validate()
        } catch {
            throw ValidationError.invalidSession(underlyingError: error)
        }
    }

    private static func cardSchemeNames(for methodType: PaymentMethodTypeConfig, session: Session) -> [String] {
        if session.isCheckoutSession {
            return session.checkoutSession?.supportedCardSchemeNames ?? []
        }
        return methodType.cardSchemes ?? []
    }
}
