//
//  SinglePaymentMethodProvider.swift
//  Airwallex
//
//  Created by Weiping Li on 2025/2/25.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import Combine
import Foundation
#if canImport(AirwallexPayment)
import AirwallexCore
import AirwallexPayment
#endif

class SinglePaymentMethodProvider: PaymentMethodProvider {
    
    let name: String
    private var supportedCardBrands: [CardBrand]?
    
    init(context: PaymentContext,
         name: String,
         supportedCardBrands: [CardBrand]? = nil) {
        self.context = context
        self.name = name
        self.supportedCardBrands = supportedCardBrands
    }
    
    // MARK: - PaymentMethodProvider
    let updatePublisher = PassthroughSubject<PaymentMethodProviderUpdateType, Never>()
    private var _selectedMethod: PaymentMethodTypeConfig?
    var selectedMethod: PaymentMethodTypeConfig? {
        get { _selectedMethod }
        set {
            _selectedMethod = newValue
            if let newValue {
                updatePublisher.send(.methodSelected(newValue))
            }
        }
    }
    
    var methods = [PaymentMethodTypeConfig]()
    
    var consents = [PaymentConsent]()

    let context: PaymentContext

    private var methodTypeDetails: GetPaymentMethodSchemaResponse?
    private var task: Task<GetPaymentMethodSchemaResponse, Error>?
    
    func getPaymentMethodTypes() async throws(AirwallexError) {
        let method: PaymentMethodTypeConfig
        switch name {
        case PaymentMethodKeys.applePay:
            method = PaymentMethodTypeConfig(
                name: name,
                displayName: NSLocalizedString("Apple Pay", bundle: .paymentSheet.language(language), comment: ""),
                transactionMode: session.transactionMode,
                resources: .init()
            )
        case PaymentMethodKeys.card:
            let brands = supportedCardBrands ?? CardBrand.allAvailable
            method = PaymentMethodTypeConfig(
                name: name,
                displayName: NSLocalizedString("Card", bundle: .paymentSheet.language(language), comment: ""),
                transactionMode: session.transactionMode,
                cardSchemes: brands,
                resources: .init()
            )
        default:
            let response = try await getPaymentMethodTypeDetails(name: name)
            guard response.hasSchema else {
                throw AirwallexError(
                    code: .invalidPaymentMethod,
                    message: "Invalid payment method"
                )
            }
            methodTypeDetails = response
            method = PaymentMethodTypeConfig(
                name: name,
                displayName: response.displayName,
                transactionMode: session.transactionMode,
                resources: .init(hasSchema: response.hasSchema, logoURL: response.logoURL)
            )
        }
        methods = [method]
        _selectedMethod = method
        updatePublisher.send(.listUpdated)
    }
    
    func getPaymentMethodTypeDetails(name: String) async throws(AirwallexError) -> GetPaymentMethodSchemaResponse {
        if let methodTypeDetails, name == self.name {
            return methodTypeDetails
        }
        do {
            guard let task, !task.isCancelled else {
                let request = GetPaymentMethodSchemaRequest(
                    name: name,
                    transactionMode: session.transactionMode,
                    lang: language.rawValue
                )
                let task = Task {
                    try await context.ensurePaymentIntent()
                    return try await apiClient.getPaymentMethodSchema(request)
                }
                self.task = task
                let response = try await task.value
                self.task = nil
                return response
            }
            return try await task.value
        } catch {
            throw AirwallexError(wrapping: error)
        }
    }
    
    func disable(consent: PaymentConsent) async throws(AirwallexError) {}
}
