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

    var apiClient: MockAPIClient
    var context: PaymentContext

    init(methods: [AWXPaymentMethodType], consents: [AWXPaymentConsent]) {
        let intent = AWXPaymentIntent()
        intent.clientSecret = "client_secret"
        intent.id = "intent_id"
        intent.customerId = "customer_id"
        intent.amount = NSDecimalNumber(value: 1)
        intent.currency = "AUD"
        let session = Session(paymentIntent: intent, countryCode: "AU")
        let apiClient = MockAPIClient()
        self.apiClient = apiClient
        self.context = PaymentContext(session: session, hostViewController: nil, apiClient: apiClient)
        self.methods = methods
        self.consents = consents
        self.selectedMethod = methods.first
    }

    var session: Session {
        get { context.session }
        set {
            let providerFactory = context.providerFactory
            context = PaymentContext(
                session: newValue,
                hostViewController: context.hostViewController,
                apiClient: apiClient
            )
            context.providerFactory = providerFactory
        }
    }
    
    var updatePublisher = PassthroughSubject<PaymentMethodProviderUpdateType, Never>()
    
    var selectedMethod: AWXPaymentMethodType?
    
    var methods: [AWXPaymentMethodType]
    
    var consents: [AWXPaymentConsent]

    var isApplePayShownAsPrimaryButton: Bool = true

    var mockSchemaDetails: AWXGetPaymentMethodTypeResponse?
    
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
