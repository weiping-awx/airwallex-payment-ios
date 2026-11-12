//
//  AWXSchemaExtensionTests.swift
//  PaymentTests
//
//  Created by Weiping Li on 2025/3/25.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexPayment
@testable import AirwallexPaymentSheet
import UIKit
import XCTest

class AWXSchemaExtensionTests: XCTestCase {

    private var mockSchema: PaymentMethodSchema!
    
    override func setUpWithError() throws {
        try super.setUpWithError()
        let data = try XCTUnwrap(Bundle.dataOfFile("method_type_online_banking"))
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let response = try decoder.decode(GetPaymentMethodSchemaResponse.self, from: data)
        mockSchema = try XCTUnwrap(response.fieldSchemas.first)
    }
    
    func testBankField() {
        let bankField = mockSchema.bankField
        XCTAssertNotNil(bankField)
        XCTAssertEqual(bankField?.type, SchemaField.FieldType.banks)
        XCTAssertEqual(bankField?.uiType, SchemaField.UIType.logoList)
        XCTAssertFalse(bankField?.hidden ?? true)
    }

    func testUIFields() {
        let uiFields = mockSchema.uiFields
        XCTAssertFalse(uiFields.isEmpty)
        XCTAssert(uiFields.count == 3)
        for field in uiFields {
            XCTAssertFalse(field.hidden)
            XCTAssertTrue([SchemaField.UIType.text, SchemaField.UIType.email, SchemaField.UIType.phone].contains(field.uiType))
        }
    }

    func testHiddenFields() {
        let hiddenFields = mockSchema.hiddenFields
        XCTAssertFalse(hiddenFields.isEmpty)
        XCTAssert(hiddenFields.count == 1)
        let countryField = hiddenFields.first!
        XCTAssertTrue(countryField.hidden)
    }

    func testParametersForHiddenFields() {
        let countryCode = "AU"
        let session = TestSessionFactory.session(countryCode: countryCode)
        let params = mockSchema.parametersForHiddenFields(session: session)
        XCTAssertEqual(params[SchemaField.Name.countryCode] as? String, countryCode)
        XCTAssertNil(params[SchemaField.Name.shipping])
    }

    func testParametersForHiddenFieldsIncludesShippingFromBilling() {
        let schema = schema(hiddenFieldName: SchemaField.Name.shipping)
        let billing = ContactInfo(firstName: "Jason", lastName: "Wang")
        let session = TestSessionFactory.session(billing: billing)

        let params = schema.parametersForHiddenFields(session: session)
        let shipping = params[SchemaField.Name.shipping] as? [AnyHashable: Any]

        XCTAssertEqual(shipping?["first_name"] as? String, "Jason")
        XCTAssertEqual(shipping?["last_name"] as? String, "Wang")
    }

    func testParametersForHiddenFieldsOmitsShippingWhenBillingIsNil() {
        let schema = schema(hiddenFieldName: SchemaField.Name.shipping)
        let params = schema.parametersForHiddenFields(session: TestSessionFactory.session())

        XCTAssertNil(params[SchemaField.Name.shipping])
    }

    private func schema(hiddenFieldName: String) -> PaymentMethodSchema {
        PaymentMethodSchema(fields: [SchemaField(name: hiddenFieldName, hidden: true)])
    }

    func testAWXFieldTextFieldType() {
        XCTAssertEqual(SchemaField.textFieldType(uiType: SchemaField.UIType.email), .email)
        XCTAssertEqual(SchemaField.textFieldType(uiType: SchemaField.UIType.phone), .phoneNumber)
        XCTAssertEqual(SchemaField.textFieldType(uiType: .unknown("unknown")), .default)
    }

    func testAWXFieldPhonePrefix() {
        let mockCountryCode = "SG"
        let mockCurrencyCode = "SGD"
        
        let prefixForCountry = SchemaField.phonePrefix(countryCode: mockCountryCode, currencyCode: nil)
        XCTAssertEqual(prefixForCountry, "+65") // Assuming "+65" is the prefix for "SG" in the test data
        
        let prefixForCurrency = SchemaField.phonePrefix(countryCode: nil, currencyCode: mockCurrencyCode)
        XCTAssertEqual(prefixForCurrency, "+65") // Assuming "+65" is the prefix for "SGD" in the test data
        
        let prefixForUnknown = SchemaField.phonePrefix(countryCode: "XX", currencyCode: "XXX")
        XCTAssertNil(prefixForUnknown)
    }
}
