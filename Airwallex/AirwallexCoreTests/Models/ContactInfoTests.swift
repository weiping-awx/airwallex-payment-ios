//
//  ContactInfoTests.swift
//  AirwallexCoreTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

@testable import AirwallexCore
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

    @Test func mergingPrefersPrimaryAndFallsBackToExisting() {
        let prefilledAddress = Address(
            countryCode: "US",
            state: "CA",
            city: "San Francisco",
            street: "1 Market St",
            postcode: "94105"
        )
        let prefilled = ContactInfo(
            firstName: "Jane",
            lastName: "Buyer",
            email: "jane@example.com",
            phoneNumber: "+14155550100",
            address: prefilledAddress
        )
        let collected = ContactInfo(email: "updated@example.com")

        let merged = ContactInfo(merging: collected, with: prefilled)
        #expect(merged.firstName == "Jane")
        #expect(merged.lastName == "Buyer")
        #expect(merged.email == "updated@example.com")
        #expect(merged.phoneNumber == "+14155550100")
        #expect(merged.address == prefilledAddress)
    }

    @Test func mergingPrimarySingleWordNameDoesNotMixFallbackLastName() {
        let prefilled = ContactInfo(firstName: "Jane", lastName: "Buyer", email: "jane@example.com")
        let collected = ContactInfo(name: "Madonna")

        let merged = ContactInfo(merging: collected, with: prefilled)
        #expect(merged.firstName == "Madonna")
        #expect(merged.lastName == nil)
        #expect(merged.email == "jane@example.com")
    }

    @Test func mergingPrefersPrimaryAddressOverFallbackAddress() {
        let prefilled = ContactInfo(
            address: Address(countryCode: "US", state: "CA", city: "San Francisco")
        )
        let collected = ContactInfo(
            address: Address(countryCode: "SG", city: "Singapore")
        )

        let merged = ContactInfo(merging: collected, with: prefilled)
        #expect(merged.address == Address(countryCode: "SG", city: "Singapore"))
    }

    @Test func mergingIgnoresEmptyPrimaryValuesAndHandlesNilFallback() {
        let prefilled = ContactInfo(
            firstName: "Jane",
            email: "jane@example.com",
            address: Address(countryCode: "US")
        )
        let emptyCollected = ContactInfo(
            firstName: "   ",
            email: "",
            address: Address(countryCode: "")
        )

        let merged = ContactInfo(merging: emptyCollected, with: prefilled)
        #expect(merged.firstName == "Jane")
        #expect(merged.email == "jane@example.com")
        #expect(merged.address == Address(countryCode: "US"))

        let withoutFallback = ContactInfo(merging: ContactInfo(email: "a@b.com"), with: nil)
        #expect(withoutFallback.email == "a@b.com")
        #expect(withoutFallback.firstName == nil)
        #expect(withoutFallback.address == nil)
    }
}
