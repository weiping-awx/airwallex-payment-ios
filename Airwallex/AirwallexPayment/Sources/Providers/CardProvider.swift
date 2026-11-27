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

    func confirmIntentWithCard(
        _ card: Card,
        saveCard: Bool
    ) async -> PaymentResult {
        do {
            try CardProvider.validate(card: card, session: session)
            SDKLogger.info("Start payment confirm. Type: Card")
            let method = PaymentMethod(
                type: PaymentMethodKeys.card,
                card: card.withBilling(card.billing?.populated)
            )

            let consentOptions: PaymentConsentOptions?
            if saveCard, let customerId = session.customerId, !customerId.isEmpty {
                let nextTriggeredBy: NextTriggerBy = session.checkoutSession?.nextTriggeredBy == .merchant ? .merchant : .customer
                consentOptions = PaymentConsentOptions(nextTriggeredBy: nextTriggeredBy)
            } else {
                consentOptions = session.paymentConsentOptions
            }

            let request = try await createConfirmIntentRequest(
                method: method,
                consentId: nil,
                consentOptions: consentOptions
            )
            return await sendConfirm(request)
        } catch {
            return .failure(error)
        }
    }

    /// Confirms a payment intent using an existing payment consent
    /// - Parameter consent: The payment consent to use for confirmation
    func confirmIntentWithConsent(_ consent: PaymentConsent) async -> PaymentResult {
        do {
            try CardProvider.validate(consent: consent, session: session)
            let methodId = consent.paymentMethod?.id
            var cvc = consent.paymentMethod?.card?.cvc
            // Collect CVC if needed for PAN cards
            if let card = consent.paymentMethod?.card,
               card.numberType == .pan && (cvc ?? "").isEmpty {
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
                } else if CardProvider.isCheckoutCollectConsentMIT(session: session) {
                    // Checkout PAYMENT + COLLECT_CONSENT + merchant: create MIT consent
                    request = try await createPaymentRequestWithConsentCreation(
                        methodId: methodId,
                        cvc: cvc,
                        consentOptions: PaymentConsentOptions(nextTriggeredBy: .merchant)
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
        } catch where error.code == .cancelled {
            return .cancel
        } catch {
            return .failure(error)
        }
    }

    func confirmIntentWithConsent(_ consentId: String, requiresCVC: Bool = false) async -> PaymentResult {
        do {
            try CardProvider.validateSubsequentPayment(consentId: consentId, session: session)
            var cvc: String?
            if requiresCVC {
                cvc = try await collectCVC()
            }
            let request = try await createPaymentRequestWithExistingConsent(consentId: consentId, cvc: cvc)
            return await sendConfirm(request)
        } catch where error.code == .cancelled {
            return .cancel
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

    /// Collects CVC for a card that requires it
    /// - Parameter consent: The associated payment consent
    @MainActor private func collectCVC(for consent: PaymentConsent? = nil) async throws(AirwallexError) -> String {
        guard let hostVC = context.hostViewController else {
            throw AirwallexError(
                code: .invalidViewHierarchy,
                message: "Host view controller not found"
            )
        }

        let result: Result<String, AirwallexError> = await withCheckedContinuation { continuation in
            let controller = CardCVCViewController(
                card: consent?.paymentMethod?.card,
                totalAmountText: session.totalAmountText,
                language: session.resolvedPaymentLanguage,
                analytics: context.analytics
            ) { result in
                continuation.resume(returning: result)
            }
            let nav = UINavigationController(rootViewController: controller)
            nav.isModalInPresentation = true
            hostVC.present(nav, animated: true)
        }

        return try result.get()
    }
}

extension CardProvider {

    func createPaymentRequestWithExistingConsent(consentId: String, cvc: String?) async throws(AirwallexError) -> ConfirmPaymentRequest {
        let method = PaymentMethod(
            type: PaymentMethodKeys.card,
            card: cvc.map { Card(cvc: $0) }
        )
        return try await createConfirmIntentRequest(method: method, consentId: consentId, consentOptions: nil)
    }

    func createPaymentRequestWithConsentCreation(
        methodId: String?,
        cvc: String?,
        consentOptions: PaymentConsentOptions
    ) async throws(AirwallexError) -> ConfirmPaymentRequest {
        let method = PaymentMethod(
            type: PaymentMethodKeys.card,
            id: methodId,
            card: cvc.map { Card(cvc: $0) }
        )
        return try await createConfirmIntentRequest(method: method, consentId: nil, consentOptions: consentOptions)
    }
}

// MARK: - Validation

extension CardProvider {

    static func validate(card: Card, session: Session) throws(AirwallexError) {
        try validateMethodTypeAndSession(paymentMethodType: nil, session: session)
        // Merchant card schemes and billing fields are enforced by the payment sheet.
        // Low-level API integration has no method type; an unsupported scheme fails on the server.
        try CardValidator.validate(
            card: card,
            nameRequired: false,
            supportedSchemes: CardBrand.allAvailable,
            language: session.resolvedPaymentLanguage
        )
    }

    static func validate(consent: PaymentConsent, session: Session) throws(AirwallexError) {
        try validateMethodTypeAndSession(paymentMethodType: nil, session: session)
        guard !consent.id.isEmpty else {
            throw AirwallexError(
                code: .invalidConsent,
                message: "Consent ID required"
            )
        }
        if session.paymentConsentOptions != nil || isCheckoutCollectConsentMIT(session: session) {
            guard consent.paymentMethod?.id != nil else {
                throw AirwallexError(
                    code: .invalidConsent,
                    message: "method id required for recurring transaction with consent"
                )
            }
        }
    }

    private static func isCheckoutCollectConsentMIT(session: Session) -> Bool {
        guard let checkoutSession = session.checkoutSession,
              checkoutSession.mode == .payment else {
            return false
        }
        return checkoutSession.configuration.paymentOptions?.paymentMethodSave?.mode == .collectConsent
            && checkoutSession.nextTriggeredBy == .merchant
    }

    static func validateSubsequentPayment(consentId: String, session: Session) throws(AirwallexError) {
        try validateMethodTypeAndSession(paymentMethodType: nil, session: session)
        guard session.transactionMode == .oneOff else {
            throw AirwallexError(
                code: .invalidConsent,
                message: "transaction mode should be oneoff for subsequent payment with consent Id"
            )
        }
        guard !consentId.isEmpty else {
            throw AirwallexError(
                code: .invalidConsent,
                message: "Consent ID required"
            )
        }
    }

    static func validateMethodTypeAndSession(
        paymentMethodType: PaymentMethodTypeConfig?,
        session: Session
    ) throws(AirwallexError) {
        if let methodType = paymentMethodType {
            guard methodType.name == PaymentMethodKeys.card else {
                let localizedString = "Invalid payment method name %@ for card payment"
                let message = String(format: localizedString, methodType.name)
                throw AirwallexError(
                    code: .invalidPaymentMethod,
                    message: message
                )
            }
            let schemes = cardSchemes(for: methodType, session: session)
            guard !schemes.isEmpty else {
                throw AirwallexError(
                    code: .invalidPaymentMethod,
                    message: "No valid card schemes for payment"
                )
            }

            let allAvailable = Set(CardBrand.allAvailable)
            for scheme in schemes {
                guard allAvailable.contains(scheme) else {
                    let localizedString = "Card scheme %@ not support for payment"
                    let message = String(format: localizedString, scheme.rawValue)
                    throw AirwallexError(
                        code: .invalidPaymentMethod,
                        message: message
                    )
                }
            }
        }
        try session.validate()
    }

    private static func cardSchemes(for methodType: PaymentMethodTypeConfig, session: Session) -> [CardBrand] {
        if session.isCheckoutSession {
            return session.checkoutSession?.supportedCardSchemes ?? []
        }
        return methodType.cardSchemes ?? []
    }
}
