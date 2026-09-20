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

    func applePayProvider(delegate: any PaymentProviderDelegate,
                          session: Session) -> ApplePayProviderProtocol

    func cardProvider(delegate: any PaymentProviderDelegate,
                      session: Session) -> CardProviderProtocol

    func redirectProvider(delegate: any PaymentProviderDelegate,
                          session: Session) async throws -> RedirectProviderProtocol
}

final class ProviderFactory: ProviderFactoryProtocol {

    func applePayProvider(delegate: any PaymentProviderDelegate,
                          session: Session) -> ApplePayProviderProtocol {
        ApplePayProvider(
            delegate: delegate,
            session: session
        )
    }

    func cardProvider(delegate: any PaymentProviderDelegate,
                      session: Session) -> CardProviderProtocol {
        CardProvider(
            delegate: delegate,
            session: session
        )
    }

    func redirectProvider(delegate: any PaymentProviderDelegate,
                          session: Session) async throws -> RedirectProviderProtocol {
        LPMProvider(
            delegate: delegate,
            session: session
        )
    }
}

protocol ApplePayProviderProtocol: PaymentProvider {
    func startPayment() throws
}

extension ApplePayProvider: ApplePayProviderProtocol {}

protocol CardProviderProtocol: PaymentProvider {

    func confirmIntentWithCard(_ card: AWXCard, billing: AWXPlaceDetails?, saveCard: Bool) async

    func confirmIntentWithConsent(_ consent: AWXPaymentConsent) async

    func confirmIntentWithConsent(_ consentId: String, requiresCVC: Bool) async
}

extension CardProvider: CardProviderProtocol {}

protocol RedirectProviderProtocol: PaymentProvider {
    func confirmPaymentIntent(with name: String, additionalInfo: [String: String]?) async

    func confirmPaymentIntent(with paymentMethod: AWXPaymentMethod) async
}

extension LPMProvider: RedirectProviderProtocol {}
