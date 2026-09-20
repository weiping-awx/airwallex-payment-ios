//
//  MockApplePayProvider.swift
//  AirwallexPaymentTests
//
//  Created by Weiping Li on 2025/8/29.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexPayment
import Foundation

class MockApplePayProvider: PaymentProvider, ApplePayProviderProtocol {
    var startPaymentCalled = false
    var shouldSucceed = true
    var resultStatus: AirwallexPaymentStatus = .failure

    init(delegate: any PaymentProviderDelegate,
         session: Session,
         shouldSucceed: Bool = true,
         resultStatus: AirwallexPaymentStatus = .failure) {
        self.shouldSucceed = shouldSucceed
        self.resultStatus = resultStatus
        super.init(delegate: delegate, session: session)
    }

    func startPayment() throws {
        startPaymentCalled = true

        Task { @MainActor in
            delegate?.providerDidStartRequest(self)

            if shouldSucceed {
                delegate?.provider(self, didCompleteWith: .success, error: nil)
            } else {
                let error = NSError(domain: "MockApplePayProvider", code: -1, userInfo: [NSLocalizedDescriptionKey: "Mock Apple Pay failure"])
                delegate?.provider(self, didCompleteWith: resultStatus, error: resultStatus == .failure ? error : nil)
            }

            delegate?.providerDidEndRequest(self)
        }
    }
}
