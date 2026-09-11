//
//  MockRedirectProvider.swift
//  AirwallexPaymentTests
//
//  Created by Weiping Li on 2025/8/29.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexPayment
import Foundation

class MockRedirectProvider: AWXDefaultProvider, RedirectProviderProtocol {
    var startPaymentCalled = false
    var shouldSucceed = true
    var completesAutomatically = true
    
    var lastPaymentMethodUsed: String?
    var lastAdditionalInfoUsed: [String: String]?
    
    init(delegate: AWXProviderDelegate,
         session: Session,
         methodType: AWXPaymentMethodType? = nil,
         shouldSucceed: Bool = true) {
        self.shouldSucceed = shouldSucceed
        super.init(delegate: delegate, session: session, paymentMethodType: methodType)
    }
    
    func confirmPaymentIntent(with name: String, additionalInfo: [String: String]?) async {
        startPaymentCalled = true
        lastPaymentMethodUsed = name
        lastAdditionalInfoUsed = additionalInfo
        
        guard completesAutomatically else { return }
        
        await MainActor.run {
            delegate?.providerDidStartRequest(self)
            
            if shouldSucceed {
                delegate?.provider(self, didCompleteWith: .success, error: nil)
            } else {
                let error = NSError(domain: "MockRedirectProvider", code: -1, userInfo: [NSLocalizedDescriptionKey: "Mock redirect payment failure"])
                delegate?.provider(self, didCompleteWith: .failure, error: error)
            }
            
            delegate?.providerDidEndRequest(self)
        }
    }

    func confirmPaymentIntent(with paymentMethod: AWXPaymentMethod) async {
        await confirmPaymentIntent(with: paymentMethod.type, additionalInfo: nil)
    }
    
    func validate(name: String) throws {
        // No implementation needed for mock
        if name.isEmpty {
            throw NSError(domain: "MockRedirectProvider", code: -2, userInfo: [NSLocalizedDescriptionKey: "Invalid payment method name"])
        }
    }
}
