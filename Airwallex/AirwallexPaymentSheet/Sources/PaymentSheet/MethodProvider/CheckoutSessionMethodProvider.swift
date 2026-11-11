//
//  CheckoutSessionMethodProvider.swift
//  AirwallexPaymentSheet
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexPayment)
import AirwallexCore
import AirwallexPayment
#endif
import Combine
import Foundation

/// Supplies checkout-session methods and consents without the legacy list APIs.
final class CheckoutSessionMethodProvider: PaymentMethodProvider {

    let context: PaymentContext
    let updatePublisher = PassthroughSubject<PaymentMethodProviderUpdateType, Never>()
    var selectedMethod: PaymentMethodTypeConfig? {
        didSet {
            if let selectedMethod {
                if isApplePayShownAsPrimaryButton {
                    assert(selectedMethod.name != PaymentMethodKeys.applePay)
                }
                updatePublisher.send(.methodSelected(selectedMethod))
            }
        }
    }

    var methods = [PaymentMethodTypeConfig]()
    var consents = [AWXPaymentConsent]()
    let isApplePayShownAsPrimaryButton: Bool
    let hidePaymentConsents: Bool
    /// Invoked after the checkout session is loaded and before the method list is published.
    var onCheckoutLoaded: ((CheckoutSessionResponse) -> Void)?

    /// fingerprint -> MIT consent object
    private var mitConsents = [String: AWXPaymentConsent]()

    init(
        context: PaymentContext,
        isApplePayShownAsPrimaryButton: Bool = true,
        hidePaymentConsents: Bool = false
    ) {
        self.context = context
        self.isApplePayShownAsPrimaryButton = isApplePayShownAsPrimaryButton
        self.hidePaymentConsents = hidePaymentConsents
    }

    func getPaymentMethodTypes() async throws {
        let checkoutResponse = try await context.ensureCheckoutSession()
        do {
            try session.validate()
        } catch {
            throw PaymentSheet.LaunchError.invalidSession(underlyingError: error)
        }
        onCheckoutLoaded?(checkoutResponse)
        methods = filterMethods((checkoutResponse.availablePaymentMethods ?? []).map { $0.includingMaestroIfNeeded() })
        if hidePaymentConsents || !methods.contains(where: { $0.name.lowercased() == PaymentMethodKeys.card }) {
            consents = []
            mitConsents = [:]
        } else {
            let converted = (checkoutResponse.paymentConsentList ?? []).map { $0.makePaymentConsent() }
            let (filteredConsents, mitConsents) = filterConsents(converted)
            consents = filteredConsents
            self.mitConsents = mitConsents
        }
        if let old = selectedMethod, let new = methods.first(where: { $0.name == old.name }) {
            selectedMethod = new
        } else if isApplePayShownAsPrimaryButton {
            selectedMethod = methods.first { $0.name != PaymentMethodKeys.applePay }
        } else {
            selectedMethod = methods.first
        }
        updatePublisher.send(.listUpdated)
        guard !methods.isEmpty else {
            throw ErrorMessage(rawValue: "No payment methods available for this transaction.")
        }
    }

    func getPaymentMethodTypeDetails(name: String) async throws -> AWXGetPaymentMethodTypeResponse {
        let request = AWXGetPaymentMethodTypeRequest()
        request.name = name
        request.transactionMode = session.transactionMode
        request.lang = language.rawValue
        return try await apiClient.getPaymentMethodSchema(request)
    }

    func disable(consent: AWXPaymentConsent) async throws {
        let request = AWXDisablePaymentConsentRequest()
        request.id = consent.id
        try await apiClient.disablePaymentConsent(request)
        let result = removeConsent(consentId: consent.id)
        assert(result, "consent should exist until it is removed")
    }

    private func removeConsent(consentId: String) -> Bool {
        if let index = consents.firstIndex(where: { $0.id == consentId }) {
            let consent = consents.remove(at: index)
            if consent.isCITConsent {
                if let fingerprint = consent.paymentMethod?.card?.fingerprint,
                   let mitConsent = mitConsents[fingerprint] {
                    consents.insert(mitConsent, at: index)
                }
            }
            if consent.isMITConsent {
                if let element = mitConsents.first(where: { $0.value.id == consentId }) {
                    mitConsents.removeValue(forKey: element.key)
                }
            }
            updatePublisher.send(.consentDeleted(consent))
            return true
        }
        return false
    }

    private func filterConsents(_ consents: [AWXPaymentConsent]) -> ([AWXPaymentConsent], [String: AWXPaymentConsent]) {
        var displayedFingerprints = Set<String>()
        var mitConsents = [String: AWXPaymentConsent]()
        var filteredConsents = [AWXPaymentConsent]()
        let cardConsents = consents.compactMap { consent -> (String, AWXPaymentConsent)? in
            guard let method = consent.paymentMethod,
                  method.type == PaymentMethodKeys.card,
                  method.card != nil,
                  method.id != nil,
                  let fingerprint = method.card?.fingerprint else {
                return nil
            }
            if consent.isCITConsent {
                displayedFingerprints.insert(fingerprint)
            }
            return (fingerprint, consent)
        }
        for (fingerprint, consent) in cardConsents {
            if consent.isCITConsent {
                filteredConsents.append(consent)
            }
            if consent.isMITConsent, mitConsents[fingerprint] == nil {
                if !displayedFingerprints.contains(fingerprint) {
                    filteredConsents.append(consent)
                }
                mitConsents[fingerprint] = consent
            }
        }
        return (filteredConsents, mitConsents)
    }

    private func filterMethods(_ methods: [PaymentMethodTypeConfig]) -> [PaymentMethodTypeConfig] {
        var seen = Set<String>()
        return methods.filter { method in
            canHandle(methodType: method, session: session) && seen.insert(method.name.lowercased()).inserted
        }
    }
}
