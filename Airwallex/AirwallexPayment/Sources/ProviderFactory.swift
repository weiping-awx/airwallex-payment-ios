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

    func redirectProvider(context: PaymentContext) -> RedirectProviderProtocol
}

final class ProviderFactory: ProviderFactoryProtocol {

    @MainActor
    func applePayProvider(context: PaymentContext) -> ApplePayProviderProtocol {
        ApplePayProvider(context: context)
    }

    func cardProvider(context: PaymentContext) -> CardProviderProtocol {
        CardProvider(context: context)
    }

    func redirectProvider(context: PaymentContext) -> RedirectProviderProtocol {
        LPMProvider(context: context)
    }
}

protocol ApplePayProviderProtocol: AnyObject {
    @MainActor
    func startPayment() async -> PaymentResult
}

extension ApplePayProvider: ApplePayProviderProtocol {}

protocol CardProviderProtocol: AnyObject {

    func confirmIntentWithCard(_ card: AWXCard, billing: AWXPlaceDetails?, saveCard: Bool) async -> PaymentResult

    func confirmIntentWithConsent(_ consent: AWXPaymentConsent) async -> PaymentResult

    func confirmIntentWithConsent(_ consentId: String, requiresCVC: Bool) async -> PaymentResult
}

extension CardProvider: CardProviderProtocol {}

protocol RedirectProviderProtocol: AnyObject {
    func confirmPaymentIntent(with name: String, additionalInfo: [String: String]?) async -> PaymentResult

    func confirmPaymentIntent(with paymentMethod: AWXPaymentMethod) async -> PaymentResult
}

extension LPMProvider: RedirectProviderProtocol {}
