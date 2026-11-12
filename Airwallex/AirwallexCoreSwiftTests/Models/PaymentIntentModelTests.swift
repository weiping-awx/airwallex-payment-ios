//
//  PaymentIntentModelTests.swift
//  AirwallexCoreSwiftTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexCoreSwift
import Testing

@Suite
struct PaymentIntentModelTests {
    @Test func decodesSnakeCaseConfirmResponse() throws {
        let data = Data("""
        {
          "id": "int_hkstwghgwguqxxwstg1",
          "status": "REQUIRES_CUSTOMER_ACTION",
          "amount": 1,
          "currency": "USD",
          "customer_id": "cus_hkstv5nj2k4u0fk4",
          "client_secret": "pa-secret",
          "payment_consent_id": "cst_from_confirm",
          "next_action": {
            "type": "redirect_form",
            "method": "POST",
            "url": "https://example.com/3ds",
            "fallback_url": "https://example.com/fallback",
            "stage": "WAITING_DEVICE_DATA_COLLECTION"
          },
          "latest_payment_attempt": {
            "id": "att_hkstwghgwguqxyqmp6p",
            "payment_consent_id": "cst_from_attempt",
            "payment_intent_id": "int_hkstwghgwguqxxwstg1",
            "status": "AUTHENTICATION_REDIRECTED",
            "failure_details": {
              "code": "issuer_declined",
              "message": "The card was declined",
              "details": {
                "original_response_code": "05",
                "original_response_message": "Do not honor"
              }
            }
          },
          "base_amount": 1
        }
        """.utf8)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let intent = try decoder.decode(PaymentIntent.self, from: data)

        #expect(intent.id == "int_hkstwghgwguqxxwstg1")
        #expect(intent.status == .requiresCustomerAction)
        #expect(intent.amount == Decimal(1))
        #expect(intent.currency == "USD")
        #expect(intent.customerId == "cus_hkstv5nj2k4u0fk4")
        #expect(intent.clientSecret == "pa-secret")
        #expect(intent.paymentConsentId == "cst_from_confirm")
        #expect(intent.nextAction?.type == "redirect_form")
        #expect(intent.nextAction?.method == "POST")
        #expect(intent.nextAction?.url == "https://example.com/3ds")
        #expect(intent.nextAction?.fallbackUrl == "https://example.com/fallback")
        #expect(intent.nextAction?.stage == "WAITING_DEVICE_DATA_COLLECTION")
        #expect(intent.latestPaymentAttempt?.id == "att_hkstwghgwguqxyqmp6p")
        #expect(intent.latestPaymentAttempt?.paymentConsentId == "cst_from_attempt")
        #expect(intent.latestPaymentAttempt?.paymentIntentId == "int_hkstwghgwguqxxwstg1")
        #expect(intent.latestPaymentAttempt?.status == .authenticationRedirected)
        #expect(intent.latestPaymentAttempt?.failureDetails?.code == "issuer_declined")
        #expect(intent.latestPaymentAttempt?.failureDetails?.message == "The card was declined")
        #expect(intent.latestPaymentAttempt?.failureDetails?.details?.originalResponseCode == "05")
        #expect(intent.latestPaymentAttempt?.failureDetails?.details?.originalResponseMessage == "Do not honor")

        #expect(intent.consentId == "cst_from_confirm")
    }

    @Test func preservesUnrecognizedStatuses() throws {
        let data = Data("""
        {
          "id": "int_unknown",
          "status": "PARTIALLY_CAPTURED",
          "latestPaymentAttempt": {
            "id": "att_unknown",
            "status": "REQUESTED_CAPTURE"
          }
        }
        """.utf8)
        let intent = try JSONDecoder().decode(PaymentIntent.self, from: data)
        #expect(intent.status == .unknown("PARTIALLY_CAPTURED"))
        #expect(intent.latestPaymentAttempt?.status == .unknown("REQUESTED_CAPTURE"))
        #expect(intent.latestPaymentAttempt?.paymentConsentId == nil)
        #expect(intent.latestPaymentAttempt?.paymentIntentId == nil)
    }

    @Test func consentIdFallsBackToLatestAttempt() {
        let intent = PaymentIntent(
            id: "int_1",
            status: .succeeded,
            latestPaymentAttempt: PaymentAttempt(
                id: "att_1",
                status: .authorized,
                paymentConsentId: "cst_attempt"
            )
        )
        #expect(intent.consentId == "cst_attempt")
    }
}
