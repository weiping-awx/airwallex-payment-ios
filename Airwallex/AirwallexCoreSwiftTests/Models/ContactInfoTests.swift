//
//  ContactInfoTests.swift
//  AirwallexCoreSwiftTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

@testable import AirwallexCoreSwift
import Testing

@Suite
struct ContactInfoTests {
    @Test func fullNameJoinsFirstAndLastName() {
        #expect(ContactInfo(firstName: "Jane", lastName: "Doe").fullName == "Jane Doe")
        #expect(ContactInfo(firstName: "Jane").fullName == "Jane")
        #expect(ContactInfo().fullName == "")
    }

    @Test func populatedIsNilWithoutContactData() {
        let contact = ContactInfo(name: "   ", address: Address(countryCode: "", city: ""))
        #expect(contact.populated == nil)
    }

    @Test func populatedKeepsAContactWithData() {
        let contact = ContactInfo(name: "Jane")
        #expect(contact.populated == contact)
    }
}
