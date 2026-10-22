//
//  MockPaymentResultDelegate.swift
//  PaymentTests
//
//  Created by Weiping Li on 2025/3/19.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
#if canImport(AirwallexCoreSwift)
import AirwallexCoreSwift
#endif
#if canImport(AirwallexPayment)
import AirwallexPayment
#endif
#if canImport(AirwallexPaymentSheet)
import AirwallexPaymentSheet
#endif
import UIKit
import XCTest

class MockPaymentResultDelegate: UIViewController {
    var result: PaymentResult?
    weak var viewController: UIViewController?
    var error: Error?
    var consentId: String?
    var presentedViewControllerSpy: UIViewController?
    var paymentMethod: String?
    var didCompleteExpectation: XCTestExpectation?

    #if canImport(AirwallexPayment)
    func record(_ result: PaymentResult) {
        self.result = result
        error = result.error
        consentId = result.consentId
        didCompleteExpectation?.fulfill()
    }
    #endif

    #if canImport(AirwallexPaymentSheet)
    func paymentElement(
        _ element: PaymentElement,
        didCompleteWith paymentMethod: String?,
        result: PaymentResult
    ) {
        self.paymentMethod = paymentMethod
        record(result)
    }

    func paymentElement(
        _ element: PaymentElement,
        onProcessingStateChangedFor paymentMethod: String?,
        isProcessing: Bool
    ) -> Bool {
        false
    }

    func paymentElement(
        _ element: PaymentElement,
        validationFailedFor paymentMethod: String?,
        invalidInputView: UIView
    ) {}
    #endif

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

#if canImport(AirwallexCoreSwift)
extension PaymentResult {
    var isSuccess: Bool {
        if case .success = self { return true }
        return false
    }

    var isInProgress: Bool {
        if case .inProgress = self { return true }
        return false
    }

    var isCancel: Bool {
        if case .cancel = self { return true }
        return false
    }

    var isFailure: Bool {
        if case .failure = self { return true }
        return false
    }
}
#endif

#if canImport(AirwallexPaymentSheet)
extension MockPaymentResultDelegate: PaymentElementDelegate {}

/// A mock delegate that handles the processing-state callback and shows its own loading indicator.
class MockProcessingStateDelegate: MockPaymentResultDelegate {
    var processingStateChangedCalled = false
    var processingStatePaymentMethod: String?
    var processingStateIsProcessing: Bool?

    override func paymentElement(
        _ element: PaymentElement,
        onProcessingStateChangedFor paymentMethod: String?,
        isProcessing: Bool
    ) -> Bool {
        processingStateChangedCalled = true
        processingStatePaymentMethod = paymentMethod
        processingStateIsProcessing = isProcessing
        return true
    }
}

/// A mock delegate that handles validation failure.
class MockValidationFailureDelegate: MockPaymentResultDelegate {
    var validationFailedCalled = false
    var validationFailedPaymentMethod: String?
    var validationFailedView: UIView?

    override func paymentElement(
        _ element: PaymentElement,
        validationFailedFor paymentMethod: String?,
        invalidInputView: UIView
    ) {
        validationFailedCalled = true
        validationFailedPaymentMethod = paymentMethod
        validationFailedView = invalidInputView
    }
}
#endif
