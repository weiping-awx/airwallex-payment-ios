//
//  AWXPaymentConsent+Extensions.swift
//  Airwallex
//
//  Created by Weiping Li on 25/8/25.
//  Copyright © 2025 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
#if canImport(AirwallexCoreSwift)
import AirwallexCoreSwift
#endif

package extension AWXPaymentConsent {
    
    var isCITConsent: Bool {
        nextTriggeredBy == NextTriggerBy.customer.rawValue
    }
    
    var isMITConsent: Bool {
        nextTriggeredBy == NextTriggerBy.merchant.rawValue
    }
}
