//
//  RequestCheckoutResponseModelTests.swift
//  AirwallexCoreSwiftTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

@testable import AirwallexCoreSwift
import XCTest

final class RequestCheckoutResponseModelTests: XCTestCase {
    func testPaymentModeHasNoConsentOptions() {
        let response = makeResponse(mode: .payment)
        XCTAssertNil(response.paymentConsentOptions)
    }

    func testSubscriptionUsesMerchantTrigger() {
        let response = makeResponse(
            mode: .subscription,
            configuration: .init(
                paymentOptions: .init(paymentMethodSave: .init(nextTriggeredBy: .merchant))
            )
        )
        XCTAssertEqual(response.paymentConsentOptions?.nextTriggeredBy, .merchant)
    }

    func testSetupDefaultsToCustomerTrigger() {
        let response = makeResponse(mode: .setup)
        XCTAssertEqual(response.paymentConsentOptions?.nextTriggeredBy, .customer)
    }

    func testBillingDetailsAreNilWithoutCustomer() {
        XCTAssertNil(makeResponse().billingDetails)
    }

    func testBillingDetailsAreNilWhenCustomerHasNoContact() {
        let response = makeResponse(
            customer: .init(name: "   ", address: .init(countryCode: "", city: ""))
        )
        XCTAssertNil(response.billingDetails)
    }

    func testBillingDetailsSplitNameAndCopyAddress() {
        let response = makeResponse(
            customer: .init(
                name: "Jane Doe",
                email: "jane@example.com",
                phoneNumber: "+61 400",
                address: .init(
                    countryCode: "AU",
                    state: "NSW",
                    city: "Sydney",
                    street: "1 George St",
                    postcode: "2000"
                )
            )
        )
        let billing = response.billingDetails
        XCTAssertEqual(billing?.firstName, "Jane")
        XCTAssertEqual(billing?.lastName, "Doe")
        XCTAssertEqual(billing?.email, "jane@example.com")
        XCTAssertEqual(billing?.phoneNumber, "+61 400")
        XCTAssertEqual(billing?.address?.countryCode, "AU")
        XCTAssertEqual(billing?.address?.state, "NSW")
        XCTAssertEqual(billing?.address?.city, "Sydney")
        XCTAssertEqual(billing?.address?.street, "1 George St")
        XCTAssertEqual(billing?.address?.postcode, "2000")
    }

    func testBillingDetailsKeepASingleName() {
        let response = makeResponse(customer: .init(name: "Jane"))
        XCTAssertEqual(response.billingDetails?.firstName, "Jane")
        XCTAssertEqual(response.billingDetails?.lastName, "")
        XCTAssertNil(response.billingDetails?.address)
    }

    private func makeResponse(
        mode: RequestCheckoutResponse.Mode = .payment,
        configuration: RequestCheckoutResponse.Configuration = .init(),
        customer: RequestCheckoutResponse.Customer? = nil
    ) -> RequestCheckoutResponse {
        RequestCheckoutResponse(
            sellerId: "seller",
            uiMode: "HOSTED",
            mode: mode,
            status: .requested,
            expiresAt: "2026-10-26T00:00:00Z",
            configuration: configuration,
            dataCollection: .init(
                billingAddress: false,
                name: false,
                email: false,
                phoneNumber: false,
                taxId: false
            ),
            customer: customer
        )
    }
}
