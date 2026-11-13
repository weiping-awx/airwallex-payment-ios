//
//  APIRequestTests.swift
//  AirwallexCoreSwiftTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

@testable import AirwallexCoreSwift
import Testing

@Suite
struct APIRequestTests {
    @Test func eventNameStripsRequestAndSnakeCasesTheTypeName() {
        #expect(GetPaymentConsentsRequest(customerId: "cus_1").eventName == "get_payment_consents")
        #expect(GetPaymentMethodTypesRequest().eventName == "get_payment_method_types")
        #expect(GetPaymentMethodSchemaRequest(name: "ideal").eventName == "get_payment_method_schema")
        #expect(GetAvailableBanksRequest(paymentMethodType: "ideal").eventName == "get_available_banks")
        #expect(ConfirmPaymentRequest().eventName == "confirm_payment")
        #expect(DisablePaymentConsentRequest(id: "cst_1").eventName == "disable_payment_consent")
        #expect(RequestCheckoutSessionRequest().eventName == "request_checkout_session")
        #expect(RetrieveCheckoutSessionRequest().eventName == "retrieve_checkout_session")
        #expect(RetrievePaymentIntentRequest(intentId: "int_1").eventName == "retrieve_payment_intent")
    }
}
