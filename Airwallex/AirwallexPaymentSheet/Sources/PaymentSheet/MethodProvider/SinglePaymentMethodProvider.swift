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
    private var supportedCardBrands: [AWXCardBrand]?
    
    init(context: PaymentContext,
         name: String,
         supportedCardBrands: [AWXCardBrand]? = nil) {
        self.context = context
        self.name = name
        self.supportedCardBrands = supportedCardBrands
    }
    
    // MARK: - PaymentMethodProvider
    let updatePublisher = PassthroughSubject<PaymentMethodProviderUpdateType, Never>()
    
    var selectedMethod: PaymentMethodTypeConfig? {
        didSet {
            if let selectedMethod {
                updatePublisher.send(.methodSelected(selectedMethod))
            }
        }
    }
    
    var methods = [PaymentMethodTypeConfig]()
    
    var consents = [AWXPaymentConsent]()

    let context: PaymentContext

    private var methodTypeDetails: AWXGetPaymentMethodTypeResponse?
    private var task: Task<AWXGetPaymentMethodTypeResponse, Error>?
    
    func getPaymentMethodTypes() async throws {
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
            var brands = supportedCardBrands ?? AWXCardBrand.allAvailable
            // Maestro is offered wherever Mastercard is supported.
            if brands.contains(.mastercard) && !brands.contains(.maestro) {
                brands.append(.maestro)
            }
            method = PaymentMethodTypeConfig(
                name: name,
                displayName: NSLocalizedString("Card", bundle: .paymentSheet.language(language), comment: ""),
                transactionMode: session.transactionMode,
                cardSchemes: brands.map(\.rawValue),
                resources: .init()
            )
        default:
            let response = try await getPaymentMethodTypeDetails(name: name)
            guard response.hasSchema else {
                throw "Invalid payment method".asError()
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
        selectedMethod = method
        updatePublisher.send(.listUpdated)
    }
    
    func getPaymentMethodTypeDetails(name: String) async throws -> AWXGetPaymentMethodTypeResponse {
        if let methodTypeDetails, name == self.name {
            return methodTypeDetails
        }
        guard let task, !task.isCancelled else {
            let request = AWXGetPaymentMethodTypeRequest()
            request.name = name
            request.transactionMode = session.transactionMode
            request.lang = language.rawValue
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
    }
    
    func disable(consent: AWXPaymentConsent) async throws {}
}
