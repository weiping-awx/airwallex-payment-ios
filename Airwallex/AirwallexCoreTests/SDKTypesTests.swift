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
        #expect(AWXSDKErrorDomain == "com.airwallex.error")
        #expect(AWXSDKErrorCode.internalError.rawValue == -1)
        #expect(AWXSDKErrorCode.userCancelled.rawValue == NSUserCancelledError)
    }
}
