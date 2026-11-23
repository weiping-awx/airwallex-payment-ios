//
//  PaymentContext+Checkout.swift
//  Airwallex
//
//  Created by Weiping Li on 2024/12/13.
//  Copyright © 2024 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
import UIKit

private enum ProviderFactoryStore {
    static let shared = ProviderFactory()
}

extension PaymentContext {
    var providerFactory: any ProviderFactoryProtocol {
        get { (providerFactoryBox as? any ProviderFactoryProtocol) ?? ProviderFactoryStore.shared }
        set { providerFactoryBox = newValue }
    }
}

/// Whether this payment method can be offered for the session.
public func canHandle(methodType: PaymentMethodTypeConfig, session: Session) -> Bool {
    guard session.transactionMode == methodType.transactionMode,
          !methodType.displayName.isEmpty,
          !methodType.name.isEmpty else {
        return false
    }

    if methodType.name == PaymentMethodKeys.card {
        return CardProvider.canHandle(session, paymentMethod: methodType)
    }
    if methodType.name == PaymentMethodKeys.applePay {
        return ApplePayProvider.canHandle(session, paymentMethod: methodType)
    }
    if methodType.name == PaymentMethodKeys.wechatPay {
        guard loadWeChatPayActionProviderClass() != nil else {
            return false
        }
        return LPMProvider.canHandle(session, paymentMethod: methodType)
    }
    return LPMProvider.canHandle(session, paymentMethod: methodType)
}

@MainActor
public extension PaymentContext {
    /// Initiates an Apple Pay transaction.
    func startApplePay() async -> PaymentResult {
        logPaymentLaunched(PaymentMethodKeys.applePay)
        return await confirmApplePay()
    }

    /// Initiates a card payment transaction.
    /// The caller owns any loading UI around this await. The result is returned here, including a consent ID when one was created.
    func startCardPayment(with card: Card,
                          saveCard: Bool = false) async -> PaymentResult {
        logPaymentLaunched(PaymentMethodKeys.card)
        return await confirmCardPayment(with: card, saveCard: saveCard)
    }

    /// Initiates a consent-based payment using a previously obtained payment consent object.
    func startConsentPayment(with consent: PaymentConsent) async -> PaymentResult {
        logPaymentLaunched(PaymentMethodKeys.card, extraInfo: [.consentId: consent.id])
        return await confirmConsentPayment(with: consent)
    }

    /// Initiates a consent-based subsequent one-off payment using a consent identifier with optional CVC requirement.
    func startConsentPayment(withId consentId: String, requiresCVC: Bool = false) async -> PaymentResult {
        logPaymentLaunched(PaymentMethodKeys.card, extraInfo: [.consentId: consentId])
        return await confirmConsentPayment(withId: consentId, requiresCVC: requiresCVC)
    }

    /// Initiates a schema-based payment transaction.
    /// The caller owns any loading UI around this await. The result is returned here, including `.inProgress` after a redirect is opened and a consent ID when one was created.
    func startRedirectPayment(with name: String, additionalInfo: [String: String]?) async -> PaymentResult {
        logPaymentLaunched(name)
        return await confirmRedirectPayment(with: name, additionalInfo: additionalInfo)
    }
}

@MainActor
package extension PaymentContext {
    func confirmApplePay() async -> PaymentResult {
        if let failure = await ensureCheckoutSessionIfNecessary() {
            logPaymentComplete(methodName: PaymentMethodKeys.applePay, result: failure)
            return failure
        }
        let provider = providerFactory.applePayProvider(context: self)
        let result = await provider.startPayment()
        logPaymentComplete(methodName: PaymentMethodKeys.applePay, result: result)
        return result
    }

    func confirmCardPayment(with card: Card,
                            saveCard: Bool = false) async -> PaymentResult {
        if let failure = await ensureCheckoutSessionIfNecessary() {
            logPaymentComplete(methodName: PaymentMethodKeys.card, result: failure)
            return failure
        }
        let provider = providerFactory.cardProvider(context: self)
        let result = await provider.confirmIntentWithCard(
            card,
            saveCard: saveCard
        )
        logPaymentComplete(methodName: PaymentMethodKeys.card, result: result)
        return result
    }

    func confirmConsentPayment(with consent: PaymentConsent) async -> PaymentResult {
        if let failure = await ensureCheckoutSessionIfNecessary() {
            logPaymentComplete(methodName: PaymentMethodKeys.card, result: failure)
            return failure
        }
        let cardProvider = providerFactory.cardProvider(context: self)
        let result = await cardProvider.confirmIntentWithConsent(consent)
        logPaymentComplete(methodName: PaymentMethodKeys.card, result: result)
        return result
    }

    func confirmConsentPayment(withId consentId: String, requiresCVC: Bool = false) async -> PaymentResult {
        if let failure = await ensureCheckoutSessionIfNecessary() {
            logPaymentComplete(methodName: PaymentMethodKeys.card, result: failure)
            return failure
        }
        let cardProvider = providerFactory.cardProvider(context: self)
        let result = await cardProvider.confirmIntentWithConsent(consentId, requiresCVC: requiresCVC)
        logPaymentComplete(methodName: PaymentMethodKeys.card, result: result)
        return result
    }

    func confirmRedirectPayment(with name: String, additionalInfo: [String: String]?) async -> PaymentResult {
        if let failure = await ensureCheckoutSessionIfNecessary() {
            logPaymentComplete(methodName: name, result: failure)
            return failure
        }
        let redirectAction = providerFactory.redirectProvider(context: self)
        let result = await redirectAction.confirmPaymentIntent(with: name, additionalInfo: additionalInfo)
        logPaymentComplete(methodName: name, result: result)
        return result
    }

    func confirmRedirectPayment(with paymentMethod: PaymentMethod) async -> PaymentResult {
        if let failure = await ensureCheckoutSessionIfNecessary() {
            logPaymentComplete(methodName: paymentMethod.type, result: failure)
            return failure
        }
        let redirectAction = providerFactory.redirectProvider(context: self)
        let result = await redirectAction.confirmPaymentIntent(with: paymentMethod)
        logPaymentComplete(methodName: paymentMethod.type, result: result)
        return result
    }
}

private extension PaymentContext {
    func ensureCheckoutSessionIfNecessary() async -> PaymentResult? {
        guard session.isCheckoutSession else { return nil }
        do {
            try await ensureCheckoutSession()
            return nil
        } catch {
            return .failure(AirwallexError(wrapping: error))
        }
    }

    func logPaymentLaunched(_ methodName: String, extraInfo: [AnalyticEvent.Fields: Any]? = nil) {
        AnalyticsLogger.bindSession(
            session: session,
            extraInfo: [
                .launchType: "api",
                .paymentMethod: methodName
            ]
        )
        AnalyticsLogger.log(
            action: .paymentLaunched,
            extraInfo: extraInfo
        )
    }

    func logPaymentComplete(methodName: String, result: PaymentResult) {
        var extraInfo: [AnalyticEvent.Fields: String] = [
            .paymentMethod: methodName
        ]
        switch result {
        case .success:
            AnalyticsLogger.log(action: .paymentSuccess, extraInfo: extraInfo)
        case .cancel:
            AnalyticsLogger.log(action: .paymentCanceled, extraInfo: extraInfo)
        case .failure(let error):
            extraInfo[.message] = error.localizedDescription
            AnalyticsLogger.log(action: .paymentFailed, extraInfo: extraInfo)
            AnalyticsLogger.log(
                error: error,
                extraInfo: [.paymentMethod: methodName]
            )
        case .inProgress:
            AnalyticsLogger.log(action: .paymentInProgress, extraInfo: extraInfo)
        }
    }
}
