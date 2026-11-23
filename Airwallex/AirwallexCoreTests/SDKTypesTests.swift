//
//  SDKTypesTests.swift
//  AirwallexCoreTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirwallexCore
import Foundation
import Testing

@Suite
struct SDKTypesTests {
    @Test func sdkErrorDomainAndCodes() {
        #expect(AirwallexError.errorDomain == "com.airwallex.error")
        #expect(AirwallexError.Code.internalError.errorCode == -1)
        #expect(AirwallexError.Code.cancelled.errorCode == NSUserCancelledError)
    }
}
