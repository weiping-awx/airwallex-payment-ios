//
//  CheckoutSessionResponseTests.swift
//  AirwallexCoreTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

@testable import AirwallexCore
import Foundation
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
        #expect(methods?.first?.cardSchemes == [.visa, .mastercard])
        #expect(methods?.first?.active == true)
    }

    @Test func decodedPaymentMethodPreservesRawSchemes() throws {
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
        #expect(method.transactionMode == .oneOff)
        #expect(method.cardSchemes == [.visa, .mastercard])
        #expect(method.resources.hasSchema == false)
        #expect(method.resources.logoURL == URL(string: "https://example.com/card.png"))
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
        #expect(method.transactionMode == TransactionMode(rawValue: ""))
        #expect(!method.resources.hasSchema)
        #expect(method.resources.logoURL == nil)
        #expect(method.cardSchemes == nil)
    }

    @Test func supportedCardSchemesPrefersNetworksOverMethodSchemes() {
        let response = checkoutResponse(
            networks: [.visa, .mastercard],
            cardSchemes: [.amex]
        )
        #expect(response.supportedCardSchemes == [.visa, .mastercard, .maestro])
    }

    @Test func supportedCardSchemesPreservesMaestroCaseInsensitively() {
        let response = checkoutResponse(networks: [CardBrand(rawValue: "Maestro")])
        #expect(response.supportedCardSchemes == [.maestro])
    }

    @Test func supportedCardSchemesFiltersUnknownDeduplicatesAndAppendsMaestro() {
        let response = checkoutResponse(
            networks: [.visa, CardBrand(rawValue: "unknown"), .mastercard, CardBrand(rawValue: "VISA"), .mastercard]
        )
        #expect(response.supportedCardSchemes == [.visa, .mastercard, .maestro])
    }

    @Test func supportedCardSchemesDoesNotFallBackWhenNetworksOnlyContainUnknownBrands() {
        let response = checkoutResponse(
            networks: [CardBrand(rawValue: "unknown")],
            cardSchemes: [.visa]
        )
        #expect(response.supportedCardSchemes.isEmpty)
    }

    @Test func supportedCardSchemesFallsBackToMethodSchemes() {
        let response = checkoutResponse(networks: [], cardSchemes: [.visa, .amex])
        #expect(response.supportedCardSchemes == [.visa, .amex])
    }

    @Test func supportedCardSchemesIsEmptyWhenNeitherSourceHasSchemes() {
        let response = checkoutResponse()
        #expect(response.supportedCardSchemes.isEmpty)
    }

    @Test func decodesPaymentIntentDataDescriptor() throws {
        let withDescriptor = """
        {
          \(requiredCheckoutJSON),
          "configuration": {},
          "paymentIntentData": { "descriptor": "Acme Store" }
        }
        """
        let decoded = try JSONDecoder().decode(CheckoutSessionResponse.self, from: Data(withDescriptor.utf8))
        #expect(decoded.paymentIntentData?.descriptor == "Acme Store")

        let withoutDescriptor = "{\(requiredCheckoutJSON), \"configuration\": {}}"
        let omitted = try JSONDecoder().decode(CheckoutSessionResponse.self, from: Data(withoutDescriptor.utf8))
        #expect(omitted.paymentIntentData == nil)
    }

    @Test func decodesLegalEntityName() throws {
        let withLegalEntity = """
        {
          \(requiredCheckoutJSON),
          "configuration": {},
          "legalEntity": { "name": "Acme Pty Ltd" }
        }
        """
        let decoded = try JSONDecoder().decode(CheckoutSessionResponse.self, from: Data(withLegalEntity.utf8))
        #expect(decoded.legalEntity?.name == "Acme Pty Ltd")

        let withoutLegalEntity = "{\(requiredCheckoutJSON), \"configuration\": {}}"
        let omitted = try JSONDecoder().decode(CheckoutSessionResponse.self, from: Data(withoutLegalEntity.utf8))
        #expect(omitted.legalEntity == nil)
    }
}

private func checkoutResponse(
    networks: [CardBrand]? = nil,
    cardSchemes: [CardBrand]? = nil
) -> CheckoutSessionResponse {
    let methods = cardSchemes.map { schemes in
        [
            PaymentMethodTypeConfig(
                name: "card",
                displayName: "Card",
                transactionMode: .oneOff,
                cardSchemes: schemes,
                resources: .init()
            )
        ]
    }
    return CheckoutSessionResponse(
        sellerId: "seller",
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
