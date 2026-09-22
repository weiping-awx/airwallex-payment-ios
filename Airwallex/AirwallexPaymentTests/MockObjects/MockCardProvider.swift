//
//  MockCardProvider.swift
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

class MockCardProvider: PaymentProvider, CardProviderProtocol {
    var startPaymentCalled = false
    var startConsentPaymentCalled = false
    var result: AirwallexPaymentResult

    var lastCardUsed: AWXCard?
    var lastBillingUsed: AWXPlaceDetails?
    var lastSaveCardValue = false
    var lastConsentUsed: AWXPaymentConsent?
    var lastConsentIdUsed: String?
    var lastRequiresCVC = false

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
                domain: "MockCardProvider",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Mock card payment failure"]
            )
            self.init(session: session, result: .failure(error))
        }
    }

    func confirmIntentWithCard(_ card: AWXCard, billing: AWXPlaceDetails?, saveCard: Bool) async -> AirwallexPaymentResult {
        startPaymentCalled = true
        lastCardUsed = card
        lastBillingUsed = billing
        lastSaveCardValue = saveCard
        return result
    }

    func confirmIntentWithConsent(_ consent: AWXPaymentConsent) async -> AirwallexPaymentResult {
        startConsentPaymentCalled = true
        lastConsentUsed = consent
        return result
    }

    func confirmIntentWithConsent(_ consentId: String, requiresCVC: Bool) async -> AirwallexPaymentResult {
        startConsentPaymentCalled = true
        lastConsentIdUsed = consentId
        lastRequiresCVC = requiresCVC
        return result
    }
}
