//
//  PaymentElementDelegate.swift
//  AirwallexPaymentSheet
//
//  Created by Weiping Li on 2025/3/19.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import UIKit
#if canImport(AirwallexCore)
import AirwallexCore
#endif
#if canImport(AirwallexPayment)
import AirwallexPayment
#endif

/// Delegate protocol for receiving payment events from `PaymentElement`.
@MainActor
public protocol PaymentElementDelegate: AnyObject {

    /// Called when payment processing state changes.
    ///
    /// Return `true` to display your own loading indicator. The default returns `false`, and the element shows its own indicator.
    /// This method is called with `isProcessing: true` when payment starts, and `isProcessing: false` when payment completes
    /// (before `didCompleteWith` is called).
    ///
    /// - Parameters:
    ///   - element: The payment element.
    ///   - paymentMethod: The name of the payment method being used (e.g., "card", "applepay"), or `nil` when it is unknown.
    ///   - isProcessing: `true` when payment starts, `false` when payment ends.
    /// - Returns: `true` if the host handled the loading indicator.
    func paymentElement(
        _ element: PaymentElement,
        onProcessingStateChangedFor paymentMethod: String?,
        isProcessing: Bool
    ) -> Bool

    /// Called when payment processing completes.
    ///
    /// - Parameters:
    ///   - element: The payment element that completed payment.
    ///   - paymentMethod: The name of the payment method used, or `nil` when it is unknown.
    ///   - result: The payment result. A created consent id is the associated value of `.success`.
    func paymentElement(
        _ element: PaymentElement,
        didCompleteWith paymentMethod: String?,
        result: AirwallexPaymentResult
    )

    /// Called when input validation fails, allowing the host app to scroll the first
    /// invalid field into the visible area.
    ///
    /// Since the payment element is embedded inside the host app's view hierarchy,
    /// the SDK cannot determine how to scroll content into view. Implement this method
    /// to ensure the provided view is visible to the user (e.g., by calling
    /// `scrollRectToVisible(_:animated:)` on the enclosing scroll view, converting
    /// the view's frame with `convert(_:from:)` as needed).
    ///
    /// - Parameters:
    ///   - element: The payment element.
    ///   - paymentMethod: The name of the payment method being validated (e.g., "card"), or `nil` when it is unknown.
    ///   - invalidInputView: The view containing the first invalid input field that should be scrolled into view.
    func paymentElement(
        _ element: PaymentElement,
        validationFailedFor paymentMethod: String?,
        invalidInputView: UIView
    )
}

public extension PaymentElementDelegate {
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
}
