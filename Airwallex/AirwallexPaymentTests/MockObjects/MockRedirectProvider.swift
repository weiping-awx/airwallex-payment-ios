//
//  MockRedirectProvider.swift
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

class MockRedirectProvider: RedirectProviderProtocol {
    var startPaymentCalled = false
    var result: PaymentResult

    var lastPaymentMethodUsed: String?
    var lastAdditionalInfoUsed: [String: String]?

    init(session _: Session,
         result: PaymentResult = .success(consentId: nil)) {
        self.result = result
    }

    convenience init(session: Session, shouldSucceed: Bool) {
        if shouldSucceed {
            self.init(session: session, result: .success(consentId: nil))
        } else {
            let error = NSError(
                domain: "MockRedirectProvider",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Mock redirect payment failure"]
            )
            self.init(session: session, result: .failure(error))
        }
    }

    func confirmPaymentIntent(with name: String, additionalInfo: [String: String]?) async -> PaymentResult {
        startPaymentCalled = true
        lastPaymentMethodUsed = name
        lastAdditionalInfoUsed = additionalInfo
        return result
    }

    func confirmPaymentIntent(with paymentMethod: AWXPaymentMethod) async -> PaymentResult {
        await confirmPaymentIntent(with: paymentMethod.type, additionalInfo: nil)
    }
}
