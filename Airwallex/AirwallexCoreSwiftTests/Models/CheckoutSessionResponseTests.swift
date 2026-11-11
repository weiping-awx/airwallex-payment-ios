//
//  CheckoutSessionResponseTests.swift
//  AirwallexCoreSwiftTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexCoreSwift
import Testing

@Suite
struct CheckoutSessionResponseTests {
    @Test func decodesAvailablePaymentMethodsArray() throws {
        let data = Data("""
        {
          \(requiredCheckoutJSON),
          "configuration": {},
          "availablePaymentMethods": [
            {
              "name": "card",
              "displayName": "Card",
              "transactionMode": "oneoff",
              "cardSchemes": ["visa", "mastercard"],
              "resources": { "hasSchema": false }
            },
            {
              "name": "wechatpay",
              "displayName": "WeChat Pay",
              "transactionMode": "oneoff",
              "resources": { "hasSchema": true }
            }
          ]
        }
        """.utf8)
        let response = try JSONDecoder().decode(CheckoutSessionResponse.self, from: data)
        let methods = response.availablePaymentMethods
        #expect(methods?.map(\.name) == ["card", "wechatpay"])
        #expect(methods?.first?.cardSchemes == ["visa", "mastercard"])
        #expect(methods?.first?.active == true)
    }

    @Test func decodedPaymentMethodKeepsSchemesUntilNormalized() throws {
        let data = Data("""
        {
          \(requiredCheckoutJSON),
          "configuration": {},
          "availablePaymentMethods": [
            {
              "name": "card",
              "displayName": "Card",
              "transactionMode": "oneoff",
              "active": true,
              "cardSchemes": [
                "visa",
                { "name": "mastercard", "displayName": "Mastercard" }
              ],
              "resources": {
                "hasSchema": false,
                "logos": {
                  "png": "https://example.com/card.png",
                  "svg": "https://example.com/card.svg"
                }
              }
            }
          ]
        }
        """.utf8)
        let method = try #require(
            try JSONDecoder().decode(CheckoutSessionResponse.self, from: data).availablePaymentMethods?.first
        )
        #expect(method.displayName == "Card")
        #expect(method.transactionMode == "oneoff")
        #expect(method.cardSchemes == ["visa", "mastercard"])
        #expect(method.resources.hasSchema == false)
        #expect(method.resources.logoURL == URL(string: "https://example.com/card.png"))

        let normalized = method.includingMaestroIfNeeded()
        #expect(normalized.cardSchemes == ["visa", "mastercard", "maestro"])
        #expect(normalized.resources.logoURL == URL(string: "https://example.com/card.png"))
    }

    @Test func decodedPaymentMethodTypeUsesFallbacks() throws {
        let data = Data("""
        {
          \(requiredCheckoutJSON),
          "configuration": {},
          "availablePaymentMethods": [
            { "name": "applepay", "displayName": "  ", "transactionMode": "" }
          ]
        }
        """.utf8)
        let method = try #require(
            try JSONDecoder().decode(CheckoutSessionResponse.self, from: data).availablePaymentMethods?.first
        )
        #expect(method.displayName == "  ")
        #expect(method.transactionMode == "")
        #expect(!method.resources.hasSchema)
        #expect(method.resources.logoURL == nil)
        #expect(method.includingMaestroIfNeeded().cardSchemes == nil)
    }

    @Test func supportedCardSchemeNamesPrefersNetworksAndAddsMaestro() {
        let response = checkoutResponse(
            networks: ["visa", "mastercard"],
            cardSchemes: ["amex"]
        )
        #expect(response.supportedCardSchemeNames == ["visa", "mastercard", "maestro"])
    }

    @Test func supportedCardSchemeNamesKeepsExistingMaestro() {
        let response = checkoutResponse(networks: ["mastercard", "Maestro"])
        #expect(response.supportedCardSchemeNames == ["mastercard", "Maestro"])
    }

    @Test func supportedCardSchemeNamesFallsBackWithoutAddingMaestro() {
        let response = checkoutResponse(networks: [], cardSchemes: ["visa", "amex"])
        #expect(response.supportedCardSchemeNames == ["visa", "amex"])
    }

    @Test func supportedCardSchemeNamesIsEmptyWhenNeitherSourceHasSchemes() {
        let response = checkoutResponse()
        #expect(response.supportedCardSchemeNames.isEmpty)
    }
}

private func checkoutResponse(
    networks: [String]? = nil,
    cardSchemes: [String]? = nil
) -> CheckoutSessionResponse {
    let methods = cardSchemes.map { schemes in
        [
            PaymentMethodTypeConfig(
                name: "card",
                displayName: "Card",
                transactionMode: "oneoff",
                cardSchemes: schemes,
                resources: .init()
            )
        ]
    }
    return CheckoutSessionResponse(
        sellerId: "seller",
        uiMode: "HOSTED",
        mode: .payment,
        status: .requested,
        expiresAt: "2026-10-26T00:00:00Z",
        configuration: .init(paymentOptions: .init(supportedCardNetworks: networks)),
        dataCollection: .init(),
        availablePaymentMethods: methods
    )
}

private let requiredCheckoutJSON = """
"sellerId": "seller", "uiMode": "HOSTED", "mode": "PAYMENT", "type": "PAYMENT", "status": "REQUESTED", \
"expiresAt": "2026-10-26T00:00:00Z", \
"dataCollection": {"billingAddress": false, "name": false, "email": false, "phoneNumber": false, "taxId": false}
"""
