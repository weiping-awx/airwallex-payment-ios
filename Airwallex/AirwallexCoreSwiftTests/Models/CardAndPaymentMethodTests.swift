//
//  CardAndPaymentMethodTests.swift
//  AirwallexCoreSwiftTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

@testable import AirwallexCoreSwift
import Foundation
import Testing

@Suite
struct CardAndPaymentMethodTests {
    @Test func cardInitializerNormalizesTwoDigitExpiryYear() {
        let billing = ContactInfo(firstName: "John", lastName: "Doe")
        let card = Card(
            number: "4111111111111111",
            expiryMonth: "04",
            expiryYear: "29",
            cvc: "123",
            name: "John Doe",
            billing: billing
        )

        #expect(card.name == "John Doe")
        #expect(card.number == "4111111111111111")
        #expect(card.expiryMonth == "04")
        #expect(card.expiryYear == "2029")
        #expect(card.cvc == "123")
        #expect(card.billing == billing)

        let fourDigitYearCard = Card(
            number: "4111111111111111",
            expiryMonth: "12",
            expiryYear: "2030",
            cvc: "456",
            name: "John Doe"
        )
        #expect(fourDigitYearCard.expiryYear == "2030")

        let nilFieldsCard = Card()
        #expect(nilFieldsCard.number == nil)
        #expect(nilFieldsCard.name == nil)
        #expect(nilFieldsCard.expiryMonth == nil)
        #expect(nilFieldsCard.expiryYear == nil)
        #expect(nilFieldsCard.cvc == nil)
    }

    @Test func cardNumberTypeOpenEnumPreservesKnownAndUnknownRawValues() throws {
        #expect(Card.NumberType(rawValue: "PAN") == .pan)
        #expect(Card.NumberType(rawValue: "EXTERNAL_NETWORK_TOKEN") == .externalNetworkToken)
        #expect(Card.NumberType(rawValue: "AIRWALLEX_NETWORK_TOKEN") == .airwallexNetworkToken)
        #expect(Card.NumberType(rawValue: "CUSTOM_TOKEN") == .unknown("CUSTOM_TOKEN"))
        #expect(Card.NumberType.unknown("CUSTOM_TOKEN").rawValue == "CUSTOM_TOKEN")

        let decoded = try JSONDecoder().decode(
            Card.self,
            from: Data(#"{"brand":"visa","last4":"1111","numberType":"FUTURE_TOKEN"}"#.utf8)
        )
        #expect(decoded.numberType == .unknown("FUTURE_TOKEN"))
    }

    @Test func cardPreservesServerBrandAndBinOnDecode() throws {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase

        let maestro56 = try decoder.decode(Card.self, from: Data(#"{"brand":"mastercard","bin":"560000"}"#.utf8))
        #expect(maestro56.brand == "mastercard")
        #expect(maestro56.bin == "560000")

        let maestro67 = try decoder.decode(Card.self, from: Data(#"{"brand":"Mastercard","bin":"670000"}"#.utf8))
        #expect(maestro67.brand == "Mastercard")
        #expect(maestro67.bin == "670000")

        let unionPay = try decoder.decode(Card.self, from: Data(#"{"brand":"union pay","bin":"620000"}"#.utf8))
        #expect(unionPay.brand == "union pay")
        #expect(unionPay.bin == "620000")

        let visa = try decoder.decode(Card.self, from: Data(#"{"brand":"visa","bin":"411111"}"#.utf8))
        #expect(visa.brand == "visa")
        #expect(visa.bin == "411111")

        let mastercardWithoutBin = try decoder.decode(Card.self, from: Data(#"{"brand":"mastercard"}"#.utf8))
        #expect(mastercardWithoutBin.brand == "mastercard")
        #expect(mastercardWithoutBin.bin == nil)
    }

    @Test func cardEncodesOnlyRequestFields() throws {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase

        let emptyData = try encoder.encode(Card())
        let emptyJSON = try #require(JSONSerialization.jsonObject(with: emptyData) as? [String: Any])
        #expect(emptyJSON.isEmpty)

        let card = Card(
            number: "4242424242424242",
            expiryMonth: "12",
            expiryYear: "2030",
            cvc: "123",
            name: "Test User",
            bin: "424242",
            last4: "4242",
            brand: "visa",
            fingerprint: "fp_123",
            billing: ContactInfo(firstName: "Test"),
            numberType: .pan
        )
        let data = try encoder.encode(card)
        let json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(json["number"] as? String == "4242424242424242")
        #expect(json["expiry_month"] as? String == "12")
        #expect(json["expiry_year"] as? String == "2030")
        #expect(json["name"] as? String == "Test User")
        #expect(json["cvc"] as? String == "123")
        #expect((json["billing"] as? [String: Any])?["first_name"] as? String == "Test")
        #expect(json["bin"] == nil)
        #expect(json["last4"] == nil)
        #expect(json["brand"] == nil)
        #expect(json["fingerprint"] == nil)
        #expect(json["number_type"] == nil)
    }

    @Test func paymentMethodAppendingAdditionalParamsMergesEntries() {
        let initial = PaymentMethod(
            type: "online_banking",
            id: "mtd_1",
            additionalParams: ["bank_name": "OLD", "country_code": "NL"]
        )
        let updated = initial.appendingAdditionalParams([
            "bank_name": "INGBNL2A",
            "flow": "mobile_app"
        ])

        #expect(updated.type == "online_banking")
        #expect(updated.id == "mtd_1")
        #expect(updated.additionalParams?["bank_name"] as? String == "INGBNL2A")
        #expect(updated.additionalParams?["country_code"] as? String == "NL")
        #expect(updated.additionalParams?["flow"] as? String == "mobile_app")
    }

    @Test func paymentMethodEncodesEncodableModelInAdditionalParams() throws {
        let shipping = ContactInfo(
            firstName: "Jane",
            lastName: "Doe",
            phoneNumber: "+61400000000",
            address: Address(countryCode: "AU", city: "Sydney")
        )
        let method = PaymentMethod(
            type: "klarna",
            additionalParams: [
                "shipping": shipping,
                "next_triggered_by": NextTriggerBy.merchant
            ]
        )

        let snakeEncoder = JSONEncoder()
        snakeEncoder.keyEncodingStrategy = .convertToSnakeCase
        let snakeData = try snakeEncoder.encode(method)
        let snakeJSON = try #require(JSONSerialization.jsonObject(with: snakeData) as? [String: Any])
        let snakeKlarna = try #require(snakeJSON["klarna"] as? [String: Any])
        #expect(snakeKlarna["next_triggered_by"] as? String == "merchant")
        let snakeShipping = try #require(snakeKlarna["shipping"] as? [String: Any])
        #expect(snakeShipping["first_name"] as? String == "Jane")
        #expect(snakeShipping["last_name"] as? String == "Doe")
        #expect(snakeShipping["phone_number"] as? String == "+61400000000")
        #expect((snakeShipping["address"] as? [String: Any])?["country_code"] as? String == "AU")

        let camelEncoder = JSONEncoder()
        camelEncoder.keyEncodingStrategy = .convertToCamelCase
        let camelData = try camelEncoder.encode(method)
        let camelJSON = try #require(JSONSerialization.jsonObject(with: camelData) as? [String: Any])
        let camelKlarna = try #require(camelJSON["klarna"] as? [String: Any])
        #expect(camelKlarna["nextTriggeredBy"] as? String == "merchant")
        let camelShipping = try #require(camelKlarna["shipping"] as? [String: Any])
        #expect(camelShipping["firstName"] as? String == "Jane")
        #expect(camelShipping["lastName"] as? String == "Doe")
        #expect(camelShipping["phoneNumber"] as? String == "+61400000000")
        #expect((camelShipping["address"] as? [String: Any])?["countryCode"] as? String == "AU")
    }

    @Test func deviceEncodesFieldsAndPopulatesCurrentMobile() throws {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase

        let device = Device(deviceId: "dev_123")
        let data = try encoder.encode(device)
        let json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])

        #expect(json["device_id"] as? String == "dev_123")
        let mobile = try #require(json["mobile"] as? [String: Any])
        #expect((mobile["os_type"] as? String)?.isEmpty == false)
        #expect((mobile["device_model"] as? String)?.isEmpty == false)
        #expect((mobile["os_version"] as? String)?.isEmpty == false)

        let riskDevice = Device.withRiskSessionId()
        #expect(riskDevice.mobile != nil)
    }
}
