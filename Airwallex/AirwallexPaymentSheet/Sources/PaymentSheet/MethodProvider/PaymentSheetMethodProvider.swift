//
//  PaymentSheetMethodProvider.swift
//  Airwallex
//
//  Created by Weiping Li on 2024/12/12.
//  Copyright © 2024 Airwallex. All rights reserved.
//

#if canImport(AirwallexPayment)
import AirwallexPayment
#endif
import Combine
import Foundation

final class PaymentSheetMethodProvider: PaymentMethodProvider {

    let context: PaymentContext
    let updatePublisher = PassthroughSubject<PaymentMethodProviderUpdateType, Never>()
    private var _selectedMethod: PaymentMethodTypeConfig?
    var selectedMethod: PaymentMethodTypeConfig? {
        get { _selectedMethod }
        set {
            _selectedMethod = newValue
            if let newValue {
                if isApplePayShownAsPrimaryButton {
                    assert(newValue.name != PaymentMethodKeys.applePay)
                }
                updatePublisher.send(.methodSelected(newValue))
            }
        }
    }

    var methods = [PaymentMethodTypeConfig]()
    var consents = [PaymentConsent]()
    let isApplePayShownAsPrimaryButton: Bool
    var orderedMethodsFilter: [String]?
    let hidePaymentConsents: Bool

    /// fingerprint -> MIT consent object
    private var mitConsents = [String: PaymentConsent]()
    private var didPublishCheckoutSession = false

    init(
        context: PaymentContext,
        isApplePayShownAsPrimaryButton: Bool = true,
        orderedMethodsFilter: [String]? = nil,
        hidePaymentConsents: Bool = false
    ) {
        self.context = context
        self.isApplePayShownAsPrimaryButton = isApplePayShownAsPrimaryButton
        self.orderedMethodsFilter = orderedMethodsFilter
        self.hidePaymentConsents = hidePaymentConsents
    }

    func getPaymentMethodTypes() async throws(AirwallexError) {
        let fetchedMethods: [PaymentMethodTypeConfig]
        let fetchedConsents: [PaymentConsent]?
        let checkoutResponse: CheckoutSessionResponse?
        if session.isCheckoutSession {
            let response = try await context.refreshCheckoutSession()
            try session.validate()
            checkoutResponse = response
            fetchedMethods = response.availablePaymentMethods ?? []
            fetchedConsents = response.paymentConsentList ?? []
        } else {
            checkoutResponse = nil
            fetchedMethods = try await getAllMethodTypes()
            fetchedConsents = nil
        }

        methods = filterMethods(fetchedMethods)

        // Only fetch consents if PaymentMethodKeys.card is in the filtered methods
        if !hidePaymentConsents,
           methods.contains(where: { $0.name.lowercased() == PaymentMethodKeys.card }) {
            let consentsResult: [PaymentConsent]
            if let fetchedConsents {
                consentsResult = fetchedConsents
            } else {
                consentsResult = try await getAllConsents()
            }
            let (filteredConsents, mitConsents) = filterConsents(consentsResult)
            consents = filteredConsents
            self.mitConsents = mitConsents
        } else {
            consents = []
            mitConsents = [:]
        }

        if let old = _selectedMethod, let new = methods.first(where: { $0.name == old.name }) {
            _selectedMethod = new
        } else if isApplePayShownAsPrimaryButton {
            _selectedMethod = methods.first { $0.name != PaymentMethodKeys.applePay }
        } else {
            _selectedMethod = methods.first
        }
        if let selected = _selectedMethod, isApplePayShownAsPrimaryButton {
            assert(selected.name != PaymentMethodKeys.applePay)
        }

        if let checkoutResponse, !didPublishCheckoutSession {
            didPublishCheckoutSession = true
            updatePublisher.send(.checkoutLoaded(checkoutResponse))
        }
        updatePublisher.send(.listUpdated)
        guard !methods.isEmpty else {
            throw AirwallexError(
                code: .noPaymentMethodsAvailable,
                message: "No payment methods available for this transaction."
            )
        }
    }

    func getPaymentMethodTypeDetails(name: String) async throws(AirwallexError) -> GetPaymentMethodSchemaResponse {
        let request = GetPaymentMethodSchemaRequest(
            name: name,
            transactionMode: session.transactionMode,
            lang: language.rawValue
        )
        return try await apiClient.getPaymentMethodSchema(request)
    }

    func disable(consent: PaymentConsent) async throws(AirwallexError) {
        let request = DisablePaymentConsentRequest(id: consent.id)
        try await apiClient.disablePaymentConsent(request)
        let result = removeConsent(consentId: consent.id)
        assert(result, "consent should exist until it is removed")
    }
}

private extension PaymentSheetMethodProvider {

    func getAllMethodTypes() async throws(AirwallexError) -> [PaymentMethodTypeConfig] {
        try await context.ensurePaymentIntent()
        let request = GetPaymentMethodTypesRequest(
            pageNum: 0,
            pageSize: 1000,
            transactionCurrency: session.currency,
            transactionMode: session.transactionMode,
            countryCode: session.countryCode,
            lang: language.rawValue
        )
        let response = try await apiClient.getPaymentMethodTypes(request)
        return response.items
    }

    func getAllConsents() async throws(AirwallexError) -> [PaymentConsent] {
        guard let customerId = session.customerId, !customerId.isEmpty else {
            return []
        }
        let request = GetPaymentConsentsRequest(
            customerId: customerId,
            status: .verified,
            pageNum: 0,
            pageSize: 1000
        )
        let response = try await apiClient.getPaymentConsents(request)
        return response.items
    }

    func filterMethods(_ methods: [PaymentMethodTypeConfig]) -> [PaymentMethodTypeConfig] {
        var seen = Set<String>()
        let availableMethods = methods.filter { method in
            canHandle(methodType: method, session: session)
                && seen.insert(method.name.lowercased()).inserted
        }
        guard let orderedMethodsFilter, !orderedMethodsFilter.isEmpty else {
            return availableMethods
        }
        let methodByName = Dictionary(
            uniqueKeysWithValues: availableMethods.map { ($0.name.lowercased(), $0) }
        )
        var selected = Set<String>()
        return orderedMethodsFilter.compactMap { name in
            let normalized = name.lowercased()
            guard selected.insert(normalized).inserted else { return nil }
            return methodByName[normalized]
        }
    }

    /// Filter consents in their original order:
    /// 1. When multiple MIT consents exist with the same fingerprint, keep the first one.
    /// 2. When CIT and MIT consents share a fingerprint, display the CIT consent and keep the MIT
    ///    consent in `mitConsents` so removing the CIT consent falls back to the MIT consent.
    func filterConsents(_ consents: [PaymentConsent]) -> ([PaymentConsent], [String: PaymentConsent]) {
        var displayedFingerprints = Set<String>()
        var mitConsents = [String: PaymentConsent]()
        var filteredConsents = [PaymentConsent]()
        let cardConsents: [(String, PaymentConsent)] = consents.compactMap { consent in
            guard consent.status == .verified,
                  let method = consent.paymentMethod,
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

    func removeConsent(consentId: String) -> Bool {
        if let index = consents.firstIndex(where: { $0.id == consentId }) {
            let consent = consents.remove(at: index)
            if consent.isCITConsent {
                // when CIT consent removed, fallback to mit consent
                if let fingerprint = consent.paymentMethod?.card?.fingerprint,
                   let mitConsent = mitConsents[fingerprint] {
                    consents.insert(mitConsent, at: index)
                }
            }
            if consent.isMITConsent {
                // also remove MIT consent from mitConsents dictionary
                // we have blocked removal of MIT consent from payment UI,
                // so this will not actually happen
                if let element = mitConsents.first(where: { $0.value.id == consentId }) {
                    mitConsents.removeValue(forKey: element.key)
                }
            }
            updatePublisher.send(.consentDeleted(consent))
            return true
        }
        return false
    }
}
