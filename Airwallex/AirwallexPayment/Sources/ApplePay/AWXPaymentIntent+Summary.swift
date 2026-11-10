//
//  AWXPaymentIntent+Summary.swift
//  AirwallexPayment
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
import Foundation
import PassKit

extension AWXPaymentIntent {
    /// A final payment summary item for this intent's amount.
    /// - Parameter label: Description shown for the total. An empty string is used when `label` is `nil`.
    func paymentSummaryItem(withTotalPriceLabel label: String?) -> PKPaymentSummaryItem {
        let item = PKPaymentSummaryItem()
        item.type = .final
        item.amount = amount
        item.label = label ?? ""
        return item
    }
}
