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
#if canImport(AirwallexCoreSwift)
import AirwallexCoreSwift
#endif
import Foundation

protocol ProviderFactoryProtocol {

    @MainActor
    func applePayProvider(context: PaymentContext) -> ApplePayProviderProtocol

    func cardProvider(context: PaymentContext) -> CardProviderProtocol

    func redirectProvider(delegate: any PaymentProviderDelegate,
                          context: PaymentContext) async throws -> RedirectProviderProtocol
}

final class ProviderFactory: ProviderFactoryProtocol {

    @MainActor
    func applePayProvider(context: PaymentContext) -> ApplePayProviderProtocol {
        ApplePayProvider(context: context)
    }

    func cardProvider(context: PaymentContext) -> CardProviderProtocol {
        CardProvider(context: context)
    }

    func redirectProvider(delegate: any PaymentProviderDelegate,
                          context: PaymentContext) async throws -> RedirectProviderProtocol {
        LPMProvider(
            delegate: delegate,
            context: context
        )
    }
}

protocol ApplePayProviderProtocol: PaymentProvider {
    @MainActor
    func startPayment() async -> AirwallexPaymentResult
}

extension ApplePayProvider: ApplePayProviderProtocol {}

protocol CardProviderProtocol: PaymentProvider {

    func confirmIntentWithCard(_ card: AWXCard, billing: AWXPlaceDetails?, saveCard: Bool) async -> AirwallexPaymentResult

    func confirmIntentWithConsent(_ consent: AWXPaymentConsent) async -> AirwallexPaymentResult

    func confirmIntentWithConsent(_ consentId: String, requiresCVC: Bool) async -> AirwallexPaymentResult
}

extension CardProvider: CardProviderProtocol {}

protocol RedirectProviderProtocol: PaymentProvider {
    func confirmPaymentIntent(with name: String, additionalInfo: [String: String]?) async

    func confirmPaymentIntent(with paymentMethod: AWXPaymentMethod) async
}

extension LPMProvider: RedirectProviderProtocol {}
