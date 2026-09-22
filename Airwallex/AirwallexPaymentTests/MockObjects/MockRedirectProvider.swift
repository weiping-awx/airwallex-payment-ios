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

class MockRedirectProvider: PaymentProvider, RedirectProviderProtocol {
    var startPaymentCalled = false
    var result: AirwallexPaymentResult

    var lastPaymentMethodUsed: String?
    var lastAdditionalInfoUsed: [String: String]?

    init(session: Session,
         result: AirwallexPaymentResult = .success(paymentConsentId: nil)) {
        self.result = result
        super.init(delegate: nil, context: PaymentContext(session: session, hostViewController: nil))
    }

    convenience init(session: Session, shouldSucceed: Bool) {
        if shouldSucceed {
            self.init(session: session, result: .success(paymentConsentId: nil))
        } else {
            let error = NSError(
                domain: "MockRedirectProvider",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Mock redirect payment failure"]
            )
            self.init(session: session, result: .failure(error))
        }
    }

    func confirmPaymentIntent(with name: String, additionalInfo: [String: String]?) async -> AirwallexPaymentResult {
        startPaymentCalled = true
        lastPaymentMethodUsed = name
        lastAdditionalInfoUsed = additionalInfo
        return result
    }

    func confirmPaymentIntent(with paymentMethod: AWXPaymentMethod) async -> AirwallexPaymentResult {
        await confirmPaymentIntent(with: paymentMethod.type, additionalInfo: nil)
    }
}
