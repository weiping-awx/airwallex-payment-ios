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
    var shouldSucceed = true

    var lastCardUsed: AWXCard?
    var lastBillingUsed: AWXPlaceDetails?
    var lastSaveCardValue = false
    var lastConsentUsed: AWXPaymentConsent?
    var lastConsentIdUsed: String?

    init(delegate: any PaymentProviderDelegate,
         session: Session,
         shouldSucceed: Bool = true) {
        self.shouldSucceed = shouldSucceed
        super.init(delegate: delegate, context: PaymentContext(session: session, hostViewController: nil))
    }

    func confirmIntentWithCard(_ card: AWXCard, billing: AWXPlaceDetails?, saveCard: Bool) async {
        startPaymentCalled = true
        lastCardUsed = card
        lastBillingUsed = billing
        lastSaveCardValue = saveCard

        await MainActor.run {
            delegate?.providerDidStartRequest(self)

            if shouldSucceed {
                delegate?.provider(self, didCompleteWith: .success, error: nil)
            } else {
                let error = NSError(domain: "MockCardProvider", code: -1, userInfo: [NSLocalizedDescriptionKey: "Mock card payment failure"])
                delegate?.provider(self, didCompleteWith: .failure, error: error)
            }

            delegate?.providerDidEndRequest(self)
        }
    }

    func confirmIntentWithConsent(_ consent: AWXPaymentConsent) async {
        startConsentPaymentCalled = true
        lastConsentUsed = consent

        await MainActor.run {
            delegate?.providerDidStartRequest(self)

            if shouldSucceed {
                delegate?.provider(self, didCompleteWith: .success, error: nil)
            } else {
                let error = NSError(domain: "MockCardProvider", code: -1, userInfo: [NSLocalizedDescriptionKey: "Mock consent payment failure"])
                delegate?.provider(self, didCompleteWith: .failure, error: error)
            }

            delegate?.providerDidEndRequest(self)
        }
    }

    func confirmIntentWithConsent(_ consentId: String, requiresCVC: Bool) async {
        startConsentPaymentCalled = true
        lastConsentIdUsed = consentId

        await MainActor.run {
            delegate?.providerDidStartRequest(self)

            if shouldSucceed {
                delegate?.provider(self, didCompleteWith: .success, error: nil)
            } else {
                let error = NSError(domain: "MockCardProvider", code: -1, userInfo: [NSLocalizedDescriptionKey: "Mock consent payment failure"])
                delegate?.provider(self, didCompleteWith: .failure, error: error)
            }

            delegate?.providerDidEndRequest(self)
        }
    }
}
