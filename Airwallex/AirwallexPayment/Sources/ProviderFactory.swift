//
//  ProviderFactory.swift
//  AirwallexPayment
//
//  Created by Weiping Li on 29/8/25.
//  Copyright © 2025 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
import Foundation

protocol ProviderFactoryProtocol {

    func applePayProvider(delegate: any AWXProviderDelegate,
                          session: Session,
                          type: AWXPaymentMethodType?) -> ApplePayProviderProtocol

    func cardProvider(delegate: any AWXProviderDelegate,
                      session: Session,
                      type: AWXPaymentMethodType?) -> CardProviderProtocol

    func redirectProvider(delegate: any AWXProviderDelegate,
                          session: Session,
                          type: AWXPaymentMethodType?) async throws -> RedirectProviderProtocol
}

final class ProviderFactory: ProviderFactoryProtocol {

    func applePayProvider(delegate: any AWXProviderDelegate,
                          session: Session,
                          type: AWXPaymentMethodType?) -> ApplePayProviderProtocol {
        ApplePayProvider(
            delegate: delegate,
            session: session,
            methodType: type
        )
    }

    func cardProvider(delegate: any AWXProviderDelegate,
                      session: Session,
                      type: AWXPaymentMethodType?) -> CardProviderProtocol {
        CardProvider(
            delegate: delegate,
            session: session,
            methodType: type
        )
    }

    func redirectProvider(delegate: any AWXProviderDelegate,
                          session: Session,
                          type: AWXPaymentMethodType?) async throws -> RedirectProviderProtocol {
        if session.paymentConsentOptions == nil {
            return LPMProvider(
                delegate: delegate,
                session: session,
                methodType: type
            )
        }
        try await session.ensurePaymentIntent()
        return AWXRedirectActionProvider(
            delegate: delegate,
            session: session,
            paymentMethodType: type
        )
    }
}

protocol ApplePayProviderProtocol: AWXDefaultProvider {
    func startPayment() throws
}

extension ApplePayProvider: ApplePayProviderProtocol {}

protocol CardProviderProtocol: AWXDefaultProvider {

    func confirmIntentWithCard(_ card: AWXCard, billing: AWXPlaceDetails?, saveCard: Bool) async

    func confirmIntentWithConsent(_ consent: AWXPaymentConsent) async

    func confirmIntentWithConsent(_ consentId: String, requiresCVC: Bool) async
}

extension CardProvider: CardProviderProtocol {}

protocol RedirectProviderProtocol: AWXDefaultProvider {
    func confirmPaymentIntent(with name: String, additionalInfo: [String: String]?) async

    func confirmPaymentIntent(with paymentMethod: AWXPaymentMethod) async

    func validate(name: String) throws
}

extension LPMProvider: RedirectProviderProtocol {}

extension AWXRedirectActionProvider: RedirectProviderProtocol {
    func confirmPaymentIntent(with name: String, additionalInfo: [String: String]?) async {
        confirmPaymentIntent(with: name, additionalInfo: additionalInfo, flow: .app)
    }

    func confirmPaymentIntent(with paymentMethod: AWXPaymentMethod) async {
        confirmPaymentIntent(with: paymentMethod, paymentConsent: nil, flow: .app)
    }
}
