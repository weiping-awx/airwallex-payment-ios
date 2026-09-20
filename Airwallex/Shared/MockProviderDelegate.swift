//
//  MockProviderDelegate.swift
//  Airwallex
//
//  Created by Weiping Li on 2025/3/24.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexPayment
import UIKit

class MockProviderDelegate: UIViewController, PaymentProviderDelegate {
    // Properties to track delegate calls
    var didStartRequest = 0
    var didEndRequest = 0
    var completionStatus: AirwallexPaymentStatus?
    var completionError: Error?
    var paymentConsentId: String?
    var paymentIntentId: String?

    func providerDidStartRequest(_ provider: PaymentProvider) {
        didStartRequest += 1
    }

    func providerDidEndRequest(_ provider: PaymentProvider) {
        didEndRequest += 1
    }

    func provider(_ provider: PaymentProvider, didInitializePaymentIntentId paymentIntentId: String) {
        self.paymentIntentId = paymentIntentId
    }

    func provider(_ provider: PaymentProvider, didCompleteWith status: AirwallexPaymentStatus, error: (any Error)?) {
        completionStatus = status
        completionError = error
    }

    func provider(_ provider: PaymentProvider, didCompleteWithPaymentConsentId consentId: String) {
        paymentConsentId = consentId
    }

    func hostViewController() -> UIViewController? {
        return self
    }

    // Reset the tracking state for tests
    func reset() {
        didStartRequest = 0
        didEndRequest = 0
        completionStatus = nil
        completionError = nil
        paymentConsentId = nil
        paymentIntentId = nil
    }

    var presentedViewControllerSpy: UIViewController?

    override var presentedViewController: UIViewController? {
        return self
    }

    override func present(_ viewControllerToPresent: UIViewController, animated flag: Bool, completion: (() -> Void)? = nil) {
        presentedViewControllerSpy = viewControllerToPresent
        completion?()
    }

    override func dismiss(animated flag: Bool, completion: (() -> Void)? = nil) {
        presentedViewControllerSpy = nil
        completion?()
    }
}
