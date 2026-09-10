//
//  MockMethodProvider.swift
//  AirwallexPaymentSheetTests
//
//  Created by Weiping Li on 2025/4/11.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexPayment
@testable import AirwallexPaymentSheet
import Combine
import Foundation

class MockMethodProvider: PaymentMethodProvider {
    func disable(consent: AWXPaymentConsent) async throws {
        consents.removeAll(where: { $0.id == consent.id })
    }
    
    var apiClient: AWXAPIClient = {
        let sessionConfiguration = URLSessionConfiguration.ephemeral
        sessionConfiguration.protocolClasses = [MockURLProtocol.self]
        let clientConfiguration = AWXAPIClientConfiguration()
        clientConfiguration.sessionConfiguration = sessionConfiguration
        let client = AWXAPIClient(configuration: clientConfiguration)
        return client
    }()
    
    var session: Session = {
        let intent = AWXPaymentIntent()
        intent.clientSecret = "client_secret"
        intent.id = "intent_id"
        intent.customerId = "customer_id"
        intent.amount = NSDecimalNumber(value: 1)
        intent.currency = "AUD"
        return Session(paymentIntent: intent, countryCode: "AU")
    }()

    var language: AWXPaymentLanguage = .english
    
    var updatePublisher = PassthroughSubject<PaymentMethodProviderUpdateType, Never>()
    
    var selectedMethod: AWXPaymentMethodType?
    
    var methods: [AWXPaymentMethodType]
    
    var consents: [AWXPaymentConsent]

    var isApplePaySelectable: Bool = false

    var mockSchemaDetails: AWXGetPaymentMethodTypeResponse?
    init(methods: [AWXPaymentMethodType], consents: [AWXPaymentConsent]) {
        self.methods = methods
        self.consents = consents
        self.selectedMethod = methods.first
    }
    
    var getPaymentMethodTypesError: Error?

    func getPaymentMethodTypes() async throws {
        if let error = getPaymentMethodTypesError {
            throw error
        }
        // Mock implementation - methods are already set via init
    }
    
    func getPaymentMethodTypeDetails(name: String) async throws -> AWXGetPaymentMethodTypeResponse {
        if let mockSchemaDetails {
            return mockSchemaDetails
        }
        fatalError()
    }
}
