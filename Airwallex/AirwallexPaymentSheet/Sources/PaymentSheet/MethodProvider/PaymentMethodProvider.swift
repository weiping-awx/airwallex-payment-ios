//
//  PaymentMethodProvider.swift
//  Airwallex
//
//  Created by Weiping Li on 2025/2/26.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import Combine
import Foundation
#if canImport(AirwallexPayment)
import AirwallexPayment
#endif

enum PaymentMethodProviderUpdateType {
    case checkoutLoaded(CheckoutSessionResponse)
    case listUpdated
    case methodSelected(PaymentMethodTypeConfig)
    case consentDeleted(PaymentConsent)
}

/// A protocol that defines a provider responsible for managing payment methods.
@MainActor protocol PaymentMethodProvider: AnyObject {

    /// The payment context shared with confirm for this UI flow.
    var context: PaymentContext { get }

    /// A publisher that sends updates related to payment methods and consents.
    var updatePublisher: PassthroughSubject<PaymentMethodProviderUpdateType, Never> { get }
    
    /// The currently selected payment method type.
    var selectedMethod: PaymentMethodTypeConfig? { get set }
    
    /// A list of available payment methods.
    var methods: [PaymentMethodTypeConfig] { get }
    
    /// A list of available card payment consents.
    var consents: [PaymentConsent] { get }

    /// Whether Apple Pay is displayed as a separate primary button outside the method list.
    var isApplePayShownAsPrimaryButton: Bool { get }
    
    /// Fetches the available payment method types.
    /// - Throws: An error if the request fails.
    func getPaymentMethodTypes() async throws(AirwallexError)

    /// Retrieves the payment method details for a payment method, typically used for LPM.
    /// - Parameter name: The name of the payment method.
    /// - Returns: A response containing the payment method details, including a list of field schemas.
    func getPaymentMethodTypeDetails(name: String) async throws(AirwallexError) -> GetPaymentMethodSchemaResponse

    /// Revokes a payment consent.
    /// - Parameter consent: The payment consent to be disabled.
    func disable(consent: PaymentConsent) async throws(AirwallexError)
}

extension PaymentMethodProvider {

    var session: Session { context.session }

    var apiClient: any InternalAPIClientProtocol { context.internalAPIClient }

    var language: PaymentLanguage { session.resolvedPaymentLanguage }

    var isApplePayShownAsPrimaryButton: Bool { true }

    var isApplePayAvailable: Bool {
        return methods.contains { $0.name == PaymentMethodKeys.applePay }
    }
    
    var applePayMethodType: PaymentMethodTypeConfig? {
        methods.first { $0.name == PaymentMethodKeys.applePay }
    }

    /// The Apple Pay method when displayed as a pinned primary button, or `nil` when inline or unavailable.
    var primaryApplePayMethod: PaymentMethodTypeConfig? {
        isApplePayShownAsPrimaryButton ? applePayMethodType : nil
    }

    /// Payment methods shown in the selectable method list (tab bar / accordion).
    /// Excludes Apple Pay when it is pinned as the primary button.
    var selectableMethods: [PaymentMethodTypeConfig] {
        guard isApplePayShownAsPrimaryButton else {
            return methods
        }
        return methods.filter { $0.name != PaymentMethodKeys.applePay }
    }

    var supportedCardSchemes: [CardBrand] {
        session.resolvedCardSchemes(fallback: method(named: PaymentMethodKeys.card)?.cardSchemes)
    }
    
    func method(named name: String) -> PaymentMethodTypeConfig? {
        methods.first { $0.name.lowercased() == name.lowercased() }
    }
    
    func consent(for identifier: String) -> PaymentConsent? {
        consents.first { $0.id == identifier }
    }
    
    /// Retrieves a list of available banks for certain online banking payment methods that require bank selection.
    /// - Parameter name: The name of the payment method.
    /// - Returns: A response containing the list of available banks.
    func getBankList(name: String) async throws(AirwallexError) -> PagedResponse<Bank> {
        let request = GetAvailableBanksRequest(
            paymentMethodType: name,
            isCheckoutSession: session.isCheckoutSession,
            countryCode: session.countryCode,
            lang: language.rawValue
        )
        return try await apiClient.getAvailableBanks(request)
    }
    
    /// Select payment method by name
    /// - Parameter name: name of the payment method
    func selectPaymentMethod(byName name: String) {
        let method = method(named: name)
        self.selectedMethod = method
    }
}
