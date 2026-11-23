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
    var consents = [PaymentConsent]()
    let isApplePayShownAsPrimaryButton: Bool
    var paymentMethods: [String]?
    var hidePaymentConsents: Bool

    /// fingerprint -> MIT consent object
    private var mitConsents = [String: PaymentConsent]()

    init(context: PaymentContext,
         isApplePayShownAsPrimaryButton: Bool = true,
         paymentMethods: [String]? = nil,
         hidePaymentConsents: Bool = false) {
        self.context = context
        self.isApplePayShownAsPrimaryButton = isApplePayShownAsPrimaryButton
        self.paymentMethods = paymentMethods
        self.hidePaymentConsents = hidePaymentConsents
    }
    
    func getPaymentMethodTypes() async throws(AirwallexError) {
        let methodsResult = try await getAllMethodTypes()
        methods = filterMethods(methodsResult)
        
        // Only fetch consents if PaymentMethodKeys.card in the filtered methods
        if methods.contains(where: { $0.name.lowercased() == PaymentMethodKeys.card }) {
            let consentsResult = try await getAllConsents()
            let (filteredConsents, mitConsents) = filterConsents(consentsResult)
            consents = filteredConsents
            self.mitConsents = mitConsents
        } else {
            consents = [PaymentConsent]()
            mitConsents = [String: PaymentConsent]()
        }
        if let old = selectedMethod, let new = methods.first(where: { $0.name == old.name }) {
            selectedMethod = new
        } else {
            if isApplePayShownAsPrimaryButton {
                selectedMethod = methods.first { $0.name != PaymentMethodKeys.applePay }
            } else {
                selectedMethod = methods.first
            }
        }
        updatePublisher.send(.listUpdated)
        guard !self.methods.isEmpty else {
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
        let request = GetPaymentMethodTypesRequest()
        request.transactionCurrency = session.currency
        request.transactionMode = session.transactionMode
        request.countryCode = session.countryCode
        request.lang = language.rawValue
        request.pageNum = 0
        request.pageSize = 1000
        let response = try await apiClient.getPaymentMethodTypes(request)
        return response.items
    }
    
    func getAllConsents() async throws(AirwallexError) -> [PaymentConsent] {
        guard let customerId = session.customerId,
              !customerId.isEmpty,
              !hidePaymentConsents else {
            return []
        }
        
        if let predefinedMethods = paymentMethods {
            guard predefinedMethods.contains(where: { $0.lowercased() == PaymentMethodKeys.card }) else {
                return []
            }
        }
        let request = GetPaymentConsentsRequest(customerId: customerId)
        request.status = "VERIFIED"
        request.pageNum = 0
        request.pageSize = 1000
        let response = try await apiClient.getPaymentConsents(request)
        return response.items
    }
    
    func filterMethods(_ methods: [PaymentMethodTypeConfig]) -> [PaymentMethodTypeConfig] {
        
        let availableMethods = methods.filter { method in
            canHandle(methodType: method, session: session)
        }
        
        // even if there is no paymmentMethods defined in session, we still need to
        // make sure the payment methods and consents are unique
        let methodDict = Dictionary(
            uniqueKeysWithValues: zip(
                availableMethods.map { $0.name.lowercased() },
                availableMethods
            )
        )
        // filter methods
        var set = Set<String>()
        var filteredMethods = [PaymentMethodTypeConfig]()
        if let predefinedMethods = paymentMethods, !predefinedMethods.isEmpty {
            for predefined in predefinedMethods.map({ $0.lowercased() }) {
                if let method = methodDict[predefined], !set.contains(predefined) {
                    filteredMethods.append(method)
                    set.insert(predefined)
                }
            }
        } else {
            for method in availableMethods {
                if set.contains(method.name) { continue }
                set.insert(method.name)
                filteredMethods.append(method)
            }
        }
        return filteredMethods
    }
    
    /// filter consents
    /// We will generally display consents in it's original order
    /// 1. When multiple MIT consents exist with the same fingerprint
    ///     keep the first one
    /// 2. when CIT and MIT consent with the same fingerprint exist
    /// display CIT cosent and keep MIT consent in mitConsents, when CIT consent removed, we should diplay MIT consent instead
    /// - Parameter consents: consents needs to be filtered
    /// - Returns: consents filtered and backup MIT consent
    func filterConsents(_ consents: [PaymentConsent]) -> ([PaymentConsent], [String: PaymentConsent]) {
        var set = Set<String>()
        var mitConsents = [String: PaymentConsent]()
        var filteredConsents = [PaymentConsent]()
        let foo: [(String, PaymentConsent)] = consents.compactMap { consent in
            guard let method = consent.paymentMethod,
                  method.type == PaymentMethodKeys.card,
                  method.card != nil,
                  method.id != nil,
                  let fingerprint = method.card?.fingerprint else {
                return nil
            }
            if consent.isCITConsent {
                set.insert(fingerprint)
            }
            return (fingerprint, consent)
        }
        
        for (fingerprint, consent) in foo {
            if consent.isCITConsent {
                filteredConsents.append(consent)
            }
            if consent.isMITConsent {
                if !mitConsents.keys.contains(fingerprint) {
                    // no CIT or MIT with same fingerprint been displayed
                    if !set.contains(fingerprint) {
                        filteredConsents.append(consent)
                    }
                    mitConsents[fingerprint] = consent
                }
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
                // so this will not actually happened
                if let element = mitConsents.first(where: { $0.value.id == consentId }) {
                    mitConsents.removeValue(forKey: element.key)
                }
            }
            updatePublisher.send(PaymentMethodProviderUpdateType.consentDeleted(consent))
            return true
        }
        
        return false
    }
}
