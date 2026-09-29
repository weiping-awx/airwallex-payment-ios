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

    var context: PaymentContext = {
        let intent = AWXPaymentIntent()
        intent.clientSecret = "client_secret"
        intent.id = "intent_id"
        intent.customerId = "customer_id"
        intent.amount = NSDecimalNumber(value: 1)
        intent.currency = "AUD"
        let session = Session(paymentIntent: intent, countryCode: "AU")
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        session.urlSessionConfiguration = configuration
        return PaymentContext(session: session, hostViewController: nil)
    }()

    var session: Session {
        get { context.session }
        set { context = PaymentContext(session: newValue, hostViewController: context.hostViewController) }
    }
    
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
