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

class MockApplePayProvider: PaymentProvider, ApplePayProviderProtocol {
    var startPaymentCalled = false
    var shouldSucceed = true
    var resultStatus: AirwallexPaymentStatus = .failure

    init(session: Session,
         shouldSucceed: Bool = true,
         resultStatus: AirwallexPaymentStatus = .failure) {
        self.shouldSucceed = shouldSucceed
        self.resultStatus = resultStatus
        super.init(context: PaymentContext(session: session, hostViewController: nil))
    }

    @MainActor
    func startPayment() async -> AirwallexPaymentResult {
        startPaymentCalled = true
        if shouldSucceed {
            return .success(paymentConsentId: nil)
        }
        switch resultStatus {
        case .cancel:
            return .cancel
        case .inProgress:
            return .inProgress
        case .success:
            return .success(paymentConsentId: nil)
        case .failure:
            return .failure(NSError(domain: "MockApplePayProvider", code: -1, userInfo: [NSLocalizedDescriptionKey: "Mock Apple Pay failure"]))
        @unknown default:
            return .failure(NSError(domain: "MockApplePayProvider", code: -1, userInfo: [NSLocalizedDescriptionKey: "Mock Apple Pay failure"]))
        }
    }
}
