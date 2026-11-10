//
//  ContactInfoTests.swift
//  AirwallexCoreSwiftTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirwallexCore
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
        #expect(contact.placeDetails == nil)
    }

    @Test func populatedKeepsAContactWithData() {
        let contact = ContactInfo(name: "Jane")
        #expect(contact.populated == contact)
    }

    @Test func placeDetailsCopiesFields() {
        let contact = ContactInfo(
            name: "Jane Doe",
            email: "jane@example.com",
            phoneNumber: "+61 400",
            address: Address(
                countryCode: "AU",
                state: "NSW",
                city: "Sydney",
                street: "1 George St",
                postcode: "2000"
            )
        )
        let billing = contact.placeDetails
        #expect(billing?.firstName == "Jane")
        #expect(billing?.lastName == "Doe")
        #expect(billing?.email == "jane@example.com")
        #expect(billing?.phoneNumber == "+61 400")
        #expect(billing?.address?.countryCode == "AU")
        #expect(billing?.address?.state == "NSW")
        #expect(billing?.address?.city == "Sydney")
        #expect(billing?.address?.street == "1 George St")
        #expect(billing?.address?.postcode == "2000")
    }

    @Test func placeDetailsUsesEmptyLastNameForASingleName() {
        let billing = ContactInfo(name: "Jane").placeDetails
        #expect(billing?.firstName == "Jane")
        #expect(billing?.lastName == "")
        #expect(billing?.address == nil)
    }
}
