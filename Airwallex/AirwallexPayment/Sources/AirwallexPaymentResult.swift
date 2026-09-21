//
//  AirwallexPaymentResult.swift
//  AirwallexPayment
//
//  Created by Weiping Li on 2026/9/21.
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
#if canImport(AirwallexCoreSwift)
import AirwallexCoreSwift
#endif
import Foundation

/// Terminal result of a payment started through `PaymentSessionHandler`.
public enum AirwallexPaymentResult {
    case success(paymentConsentId: String?)
    case inProgress
    case cancel
    case failure(Error)

    public var status: AirwallexPaymentStatus {
        switch self {
        case .success:
            return .success
        case .inProgress:
            return .inProgress
        case .cancel:
            return .cancel
        case .failure:
            return .failure
        }
    }

    public var error: Error? {
        if case let .failure(error) = self {
            return error
        }
        return nil
    }

    public var paymentConsentId: String? {
        if case let .success(paymentConsentId) = self {
            return paymentConsentId.flatMap { $0.isEmpty ? nil : $0 }
        }
        return nil
    }

    package init(_ result: ActionResult) {
        switch result {
        case .success(let paymentConsentId):
            self = .success(paymentConsentId: paymentConsentId)
        case .inProgress:
            self = .inProgress
        case .cancel:
            self = .cancel
        case .failure(let error):
            self = .failure(error)
        }
    }
}
