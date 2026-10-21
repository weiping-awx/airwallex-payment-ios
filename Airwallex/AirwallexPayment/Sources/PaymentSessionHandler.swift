//
//  PaymentSessionHandler.swift
//  Airwallex
//
//  Created by Weiping Li on 2024/12/13.
//  Copyright © 2024 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
#if canImport(AirwallexCoreSwift)
import AirwallexCoreSwift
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
public func canHandle(methodType: AWXPaymentMethodType, session: Session) -> Bool {
    guard session.transactionMode == methodType.transactionMode,
          !methodType.displayName.isEmpty,
          !methodType.name.isEmpty else {
        return false
    }

    if methodType.name == AWXCardKey {
        return CardProvider.canHandle(session, paymentMethod: methodType)
    }
    if methodType.name == AWXApplePayKey {
        return ApplePayProvider.canHandle(session, paymentMethod: methodType)
    }
    if methodType.name == AWXWeChatPayKey {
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
    func startApplePay() async -> AirwallexPaymentResult {
        logPaymentLaunched(AWXApplePayKey)
        return await confirmApplePay()
    }

    /// Initiates a card payment transaction.
    /// The caller owns any loading UI around this await. The result is returned here, including a consent ID when one was created.
    func startCardPayment(with card: AWXCard,
                          billing: AWXPlaceDetails?,
                          saveCard: Bool = false) async -> AirwallexPaymentResult {
        logPaymentLaunched(AWXCardKey)
        return await confirmCardPayment(with: card, billing: billing, saveCard: saveCard)
    }

    /// Initiates a consent-based payment using a previously obtained payment consent object.
    func startConsentPayment(with consent: AWXPaymentConsent) async -> AirwallexPaymentResult {
        logPaymentLaunched(AWXCardKey, extraInfo: [.consentId: consent.id])
        return await confirmConsentPayment(with: consent)
    }

    /// Initiates a consent-based subsequent one-off payment using a consent identifier with optional CVC requirement.
    func startConsentPayment(withId consentId: String, requiresCVC: Bool = false) async -> AirwallexPaymentResult {
        logPaymentLaunched(AWXCardKey, extraInfo: [.consentId: consentId])
        return await confirmConsentPayment(withId: consentId, requiresCVC: requiresCVC)
    }

    /// Initiates a schema-based payment transaction.
    /// The caller owns any loading UI around this await. The result is returned here, including `.inProgress` after a redirect is opened and a consent ID when one was created.
    func startRedirectPayment(with name: String, additionalInfo: [String: String]?) async -> AirwallexPaymentResult {
        logPaymentLaunched(name)
        return await confirmRedirectPayment(with: name, additionalInfo: additionalInfo)
    }
}

@MainActor
package extension PaymentContext {
    func confirmApplePay() async -> AirwallexPaymentResult {
        let provider = providerFactory.applePayProvider(context: self)
        let result = await provider.startPayment()
        logPaymentComplete(methodName: AWXApplePayKey, status: result.status, error: result.error)
        return result
    }

    func confirmCardPayment(with card: AWXCard,
                            billing: AWXPlaceDetails?,
                            saveCard: Bool = false) async -> AirwallexPaymentResult {
        let provider = providerFactory.cardProvider(context: self)
        let result = await provider.confirmIntentWithCard(
            card,
            billing: billing,
            saveCard: saveCard
        )
        logPaymentComplete(methodName: AWXCardKey, status: result.status, error: result.error)
        return result
    }

    func confirmConsentPayment(with consent: AWXPaymentConsent) async -> AirwallexPaymentResult {
        let cardProvider = providerFactory.cardProvider(context: self)
        let result = await cardProvider.confirmIntentWithConsent(consent)
        logPaymentComplete(methodName: AWXCardKey, status: result.status, error: result.error)
        return result
    }

    func confirmConsentPayment(withId consentId: String, requiresCVC: Bool = false) async -> AirwallexPaymentResult {
        assert(session.paymentConsentOptions == nil, "If you want to generate a new consent from an existing one, confirm using the payment consent object instead of just the consent ID.")
        let cardProvider = providerFactory.cardProvider(context: self)
        let result = await cardProvider.confirmIntentWithConsent(consentId, requiresCVC: requiresCVC)
        logPaymentComplete(methodName: AWXCardKey, status: result.status, error: result.error)
        return result
    }

    func confirmRedirectPayment(with name: String, additionalInfo: [String: String]?) async -> AirwallexPaymentResult {
        let redirectAction = providerFactory.redirectProvider(context: self)
        let result = await redirectAction.confirmPaymentIntent(with: name, additionalInfo: additionalInfo)
        logPaymentComplete(methodName: name, status: result.status, error: result.error)
        return result
    }

    func confirmRedirectPayment(with paymentMethod: AWXPaymentMethod) async -> AirwallexPaymentResult {
        let redirectAction = providerFactory.redirectProvider(context: self)
        let result = await redirectAction.confirmPaymentIntent(with: paymentMethod)
        logPaymentComplete(methodName: paymentMethod.type, status: result.status, error: result.error)
        return result
    }
}

private extension PaymentContext {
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

    func logPaymentComplete(methodName: String, status: AirwallexPaymentStatus, error: (any Error)?) {
        var extraInfo: [AnalyticEvent.Fields: String] = [
            .paymentMethod: methodName
        ]
        switch status {
        case .success:
            AnalyticsLogger.log(action: .paymentSuccess, extraInfo: extraInfo)
        case .cancel:
            AnalyticsLogger.log(action: .paymentCanceled, extraInfo: extraInfo)
        case .failure:
            if let message = error?.localizedDescription {
                extraInfo[.message] = message
            }
            AnalyticsLogger.log(action: .paymentFailed, extraInfo: extraInfo)
        case .inProgress:
            AnalyticsLogger.log(action: .paymentInProgress, extraInfo: extraInfo)
        }
    }
}

/// Sheet-facing wrapper around `PaymentContext.confirm*`.
///
/// Section-controller tests replace this through `PaymentSessionHandlerFactory`.
/// The wrapper does not log an API launch.
@MainActor
package class PaymentSessionHandler {
    let context: PaymentContext

    var session: Session {
        context.session
    }

    package init(context: PaymentContext) {
        self.context = context
    }

    package func confirmApplePay() async -> AirwallexPaymentResult {
        await context.confirmApplePay()
    }

    package func confirmCardPayment(with card: AWXCard,
                                    billing: AWXPlaceDetails?,
                                    saveCard: Bool = false) async -> AirwallexPaymentResult {
        await context.confirmCardPayment(with: card, billing: billing, saveCard: saveCard)
    }

    package func confirmConsentPayment(with consent: AWXPaymentConsent) async -> AirwallexPaymentResult {
        await context.confirmConsentPayment(with: consent)
    }

    package func confirmRedirectPayment(with paymentMethod: AWXPaymentMethod) async -> AirwallexPaymentResult {
        await context.confirmRedirectPayment(with: paymentMethod)
    }
}
