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
    func disable(consent: PaymentConsent) async throws(AirwallexError) {
        consents.removeAll(where: { $0.id == consent.id })
    }

    var apiClient: MockAPIClient
    var context: PaymentContext

    init(
        methods: [PaymentMethodTypeConfig],
        consents: [PaymentConsent],
        isApplePayShownAsPrimaryButton: Bool = true
    ) {
        let intent = PaymentIntent(
            id: "intent_id",
            status: .requiresPaymentMethod,
            amount: 1,
            currency: "AUD",
            customerId: "customer_id",
            clientSecret: "client_secret"
        )
        let session = Session(paymentIntent: intent, countryCode: "AU")
        let apiClient = MockAPIClient()
        self.apiClient = apiClient
        self.context = PaymentContext(session: session, hostViewController: nil, apiClient: apiClient)
        self.methods = methods
        self.consents = consents
        self.isApplePayShownAsPrimaryButton = isApplePayShownAsPrimaryButton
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
    
    var selectedMethod: PaymentMethodTypeConfig?
    
    var methods: [PaymentMethodTypeConfig]
    
    var consents: [PaymentConsent]

    var isApplePayShownAsPrimaryButton: Bool = true

    var mockSchemaDetails: GetPaymentMethodSchemaResponse?
    
    var getPaymentMethodTypesError: AirwallexError?

    func getPaymentMethodTypes() async throws(AirwallexError) {
        if let error = getPaymentMethodTypesError {
            throw error
        }
        // Mock implementation - methods are already set via init
        updatePublisher.send(.listUpdated)
    }
    
    func getPaymentMethodTypeDetails(name: String) async throws(AirwallexError) -> GetPaymentMethodSchemaResponse {
        if let mockSchemaDetails {
            return mockSchemaDetails
        }
        fatalError()
    }
}
