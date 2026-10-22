//
//  MockApplePayProvider.swift
//  AirwallexPaymentTests
//
//  Created by Weiping Li on 2025/8/29.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
#if canImport(AirwallexCoreSwift)
import AirwallexCoreSwift
#endif
@testable import AirwallexPayment
import Foundation

class MockApplePayProvider: ApplePayProviderProtocol {
    var startPaymentCalled = false
    var shouldSucceed = true
    var result: PaymentResult = .failure(
        NSError(domain: "MockApplePayProvider", code: -1, userInfo: [NSLocalizedDescriptionKey: "Mock Apple Pay failure"])
    )

    init(session _: Session,
         shouldSucceed: Bool = true,
         result: PaymentResult = .failure(
            NSError(domain: "MockApplePayProvider", code: -1, userInfo: [NSLocalizedDescriptionKey: "Mock Apple Pay failure"])
         )) {
        self.shouldSucceed = shouldSucceed
        self.result = result
    }

    @MainActor
    func startPayment() async -> PaymentResult {
        startPaymentCalled = true
        if shouldSucceed {
            return .success(consentId: nil)
        }
        return result
    }
}
