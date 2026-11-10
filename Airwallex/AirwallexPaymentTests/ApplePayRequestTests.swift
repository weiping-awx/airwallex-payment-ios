//
//  ApplePayRequestTests.swift
//  AirwallexPaymentTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

@testable import AirwallexCore
@testable import AirwallexPayment
import Contacts
import PassKit
import XCTest

final class ApplePayRequestTests: XCTestCase {
    func testPaymentSummaryItemUsesLabelAndAmount() {
        let intent = AWXPaymentIntent()
        let amount = NSDecimalNumber(string: "1234.5")
        intent.amount = amount

        let item = intent.paymentSummaryItem(withTotalPriceLabel: "label")

        XCTAssertEqual(item.label, "label")
        XCTAssertEqual(item.type, .final)
        XCTAssertEqual(item.amount, amount)
    }

    func testPaymentSummaryItemUsesEmptyLabelWhenMissing() {
        let intent = AWXPaymentIntent()
        intent.amount = NSDecimalNumber(string: "1234.5")

        let item = intent.paymentSummaryItem(withTotalPriceLabel: nil)

        XCTAssertEqual(item.label, "")
    }

    func testConvertToPaymentContact() {
        let details = AWXPlaceDetails()
        details.firstName = "firstName"
        details.lastName = "lastName"
        details.email = nil
        details.phoneNumber = nil

        let address = AWXAddress()
        address.countryCode = "AU"
        address.city = "Melbourne"
        address.street = "Name St."
        address.state = "VIC"
        address.postcode = "3000"
        details.address = address

        let contact = details.convertToPaymentContact()

        XCTAssertEqual(contact.name?.givenName, "firstName")
        XCTAssertEqual(contact.name?.familyName, "lastName")
        XCTAssertEqual(contact.postalAddress?.isoCountryCode, "AU")
        XCTAssertEqual(contact.postalAddress?.city, "Melbourne")
        XCTAssertEqual(contact.postalAddress?.street, "Name St.")
        XCTAssertEqual(contact.postalAddress?.state, "VIC")
        XCTAssertEqual(contact.postalAddress?.postalCode, "3000")
        XCTAssertNil(contact.emailAddress)
        XCTAssertNil(contact.phoneNumber)
    }

    func testPayloadForRequest() {
        let contact = PKContact()
        contact.emailAddress = "email@address.com"

        var name = PersonNameComponents()
        name.givenName = "firstName"
        name.familyName = "lastName"
        contact.name = name
        contact.phoneNumber = CNPhoneNumber(stringValue: "12345678")

        let address = CNMutablePostalAddress()
        address.isoCountryCode = "AU"
        address.city = "Melbourne"
        address.postalCode = "3008"
        address.state = "VIC"
        address.street = "Name St."
        contact.postalAddress = address

        let payload = contact.payloadForRequest()
        let expected: [String: Any] = [
            "email": "email@address.com",
            "first_name": "firstName",
            "last_name": "lastName",
            "phone_number": "12345678",
            "address": [
                "country_code": "AU",
                "city": "Melbourne",
                "postcode": "3008",
                "state": "VIC",
                "street": "Name St."
            ]
        ]

        XCTAssertEqual(payload as NSDictionary, expected as NSDictionary)
    }

    func testPayloadForRequestWithPartialNilValues() {
        let contact = PKContact()
        var name = PersonNameComponents()
        name.givenName = nil
        name.familyName = "lastName"
        contact.name = name

        let address = CNMutablePostalAddress()
        address.isoCountryCode = ""
        address.city = ""
        address.postalCode = ""
        address.state = ""
        address.street = ""
        contact.postalAddress = address

        let payload = contact.payloadForRequest()
        let expected: [String: Any] = [
            "last_name": "lastName",
            "address": [
                "country_code": "",
                "city": "",
                "postcode": "",
                "state": "",
                "street": ""
            ]
        ]

        XCTAssertEqual(payload as NSDictionary, expected as NSDictionary)
    }

    func testPayloadForRequestWithAllNilValues() {
        let contact = PKContact()
        XCTAssertEqual(contact.payloadForRequest() as NSDictionary, [:] as NSDictionary)
    }

    func testTypeNameForRequest() {
        let expectations: [(PKPaymentMethodType, String)] = [
            (.credit, "credit"),
            (.debit, "debit"),
            (.store, "store"),
            (.prepaid, "prepaid"),
            (.eMoney, "emoney"),
            (.unknown, "unknown")
        ]

        for (type, name) in expectations {
            let method = StubPaymentMethod(type: type, network: nil)
            XCTAssertEqual(method.typeNameForRequest(), name)
        }
    }

    func testTokenPayloadForRequest() throws {
        let paymentJSON: [String: Any] = [
            "header": [
                "ephemeralPublicKey": "ephemeralPublicKey",
                "publicKeyHash": "publicKeyHash",
                "transactionId": "transactionId"
            ],
            "data": "data",
            "version": "version",
            "signature": "signature"
        ]
        let paymentData = try JSONSerialization.data(withJSONObject: paymentJSON)
        let method = StubPaymentMethod(type: .debit, network: PKPaymentNetwork(rawValue: "visa"))
        let token = StubPaymentToken(paymentData: paymentData, paymentMethod: method)

        let payload = try token.payloadForRequest(withBilling: nil)
        let expected: [String: Any] = [
            "card_brand": "visa",
            "card_type": "debit",
            "data": "data",
            "ephemeral_public_key": "ephemeralPublicKey",
            "public_key_hash": "publicKeyHash",
            "transaction_id": "transactionId",
            "signature": "signature",
            "version": "version"
        ]
        XCTAssertEqual(payload as NSDictionary, expected as NSDictionary)

        let billingPayload = ["key": "value"]
        let payloadWithBilling = try token.payloadForRequest(withBilling: billingPayload)
        var expectedWithBilling = expected
        expectedWithBilling["billing"] = billingPayload
        XCTAssertEqual(payloadWithBilling as NSDictionary, expectedWithBilling as NSDictionary)
    }

    func testTokenPayloadOmitsMissingField() throws {
        let paymentJSON: [String: Any] = [
            "header": [
                "ephemeralPublicKey": "ephemeralPublicKey",
                "publicKeyHash": "publicKeyHash",
                "transactionId": "transactionId"
            ],
            "data": "data",
            "version": "version"
        ]
        let paymentData = try JSONSerialization.data(withJSONObject: paymentJSON)
        let token = StubPaymentToken(
            paymentData: paymentData,
            paymentMethod: StubPaymentMethod(type: .debit, network: PKPaymentNetwork(rawValue: "visa"))
        )

        let payload = try token.payloadForRequest(withBilling: nil)

        XCTAssertNil(payload["signature"])
        XCTAssertEqual(payload["data"] as? String, "data")
    }

    func testTokenPayloadForRequestWithInvalidJSON() {
        let token = StubPaymentToken(paymentData: Data("invalidJSON".utf8), paymentMethod: StubPaymentMethod(type: .unknown, network: nil))
        XCTAssertThrowsError(try token.payloadForRequest(withBilling: nil))
    }

    func testUITestingMockReplacesPaymentData() {
        let mock = #"{"data":"mock"}"#
        let resolved = PKPaymentToken.paymentDataForRequest(
            Data("original".utf8),
            environment: [
                "IS_UI_TESTING": "1",
                "UI_TESTING_MOCK_APPLEPAY_TOKEN": mock
            ]
        )
        XCTAssertEqual(resolved, Data(mock.utf8))
    }

    func testUITestingMockIgnoredUnlessEnabled() {
        let original = Data("original".utf8)
        let resolved = PKPaymentToken.paymentDataForRequest(
            original,
            environment: ["UI_TESTING_MOCK_APPLEPAY_TOKEN": "mock"]
        )
        XCTAssertEqual(resolved, original)
    }
}

private final class StubPaymentMethod: PKPaymentMethod {
    private let stubbedType: PKPaymentMethodType
    private let stubbedNetwork: PKPaymentNetwork?

    init(type: PKPaymentMethodType, network: PKPaymentNetwork?) {
        stubbedType = type
        stubbedNetwork = network
        super.init()
    }

    override var type: PKPaymentMethodType { stubbedType }
    override var network: PKPaymentNetwork? { stubbedNetwork }
}

private final class StubPaymentToken: PKPaymentToken {
    private let stubbedPaymentData: Data
    private let stubbedPaymentMethod: PKPaymentMethod

    init(paymentData: Data, paymentMethod: PKPaymentMethod) {
        stubbedPaymentData = paymentData
        stubbedPaymentMethod = paymentMethod
        super.init()
    }

    override var paymentData: Data { stubbedPaymentData }
    override var paymentMethod: PKPaymentMethod { stubbedPaymentMethod }
}
