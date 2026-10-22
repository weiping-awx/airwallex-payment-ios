//
//  PaymentSheetUIContext.swift
//  AirwallexPaymentSheet
//
//  Created by Weiping Li on 2025/1/28.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import UIKit
#if canImport(AirwallexPayment)
import AirwallexCore
import AirwallexPayment
#endif

/// Payment UI context for payment sheet with additional configuration options.
///

@MainActor
class PaymentSheetUIContext {

    weak var viewController: UIViewController?
    var onPaymentResult: PaymentSheet.PaymentResultHandler?

    /// A block type for dismissing the payment UI.
    /// The block takes a completion handler that should be called after dismissal is complete.
    typealias DismissActionBlock = (@escaping () -> Void) -> Void
    var dismissAction: DismissActionBlock?

    init(language: AWXPaymentLanguage = .english,
         onPaymentResult: PaymentSheet.PaymentResultHandler? = nil) {
        self.language = language
        self.onPaymentResult = onPaymentResult
    }

    func completePaymentSession() async {
        await withCheckedContinuation { continuation in
            guard let dismissAction else {
                continuation.resume()
                return
            }
            dismissAction {
                continuation.resume()
            }
            self.dismissAction = nil
        }
    }

    // MARK: - Sheet-specific

    /// The layout style for payment UI sections.
    var layout: PaymentSheet.Layout = .tab

    /// Whether this context is for an embedded payment element.
    /// When true, section controllers should use zero horizontal insets.
    var isEmbedded: Bool { paymentElement != nil }

    /// Configuration for the Apple Pay button.
    var applePayButtonConfiguration = PaymentSheet.Configuration.ApplePayButton()

    /// Configuration for the checkout button.
    var checkoutButtonConfiguration = PaymentSheet.Configuration.CheckoutButton()

    /// Whether the save-card toggle starts selected.
    var autoSaveCardForFuturePayments = true

    /// Billing fields the card form collects.
    var requiredBillingContactFields: RequiredBillingContactFields = .name

    /// Language scoped to this payment UI instance.
    let language: AWXPaymentLanguage

    func apply(_ configuration: PaymentSheet.Configuration) {
        Palette.tintColor = configuration.appearance.tintColor
        layout = configuration.layout
        applePayButtonConfiguration = configuration.applePayButton
        checkoutButtonConfiguration = configuration.checkoutButton
        autoSaveCardForFuturePayments = configuration.autoSaveCardForFuturePayments
        requiredBillingContactFields = configuration.requiredBillingContactFields
    }

    /// Whether Apple Pay pinned at top.
    var showsApplePayAsPrimaryButton: Bool {
        applePayButtonConfiguration.showsAsPrimaryButton
    }

    /// Weak reference to the payment element for delegate callbacks (embedded only).
    weak var paymentElement: PaymentElement?

    /// Shared image loader for payment method icons.
    private(set) lazy var imageLoader = ImageLoader()

    /// Factory for creating payment session handlers.
    /// Can be replaced with a mock factory for testing.
    lazy var paymentSessionHandlerFactory: PaymentSessionHandlerFactory = DefaultPaymentSessionHandlerFactory()
}

// MARK: - PaymentSectionController Protocol

/// Protocol for section controllers that handle payment checkout.
@MainActor
protocol PaymentSectionController: SectionController where SectionType == PaymentSectionType, ItemType == String {
    var paymentUIContext: PaymentSheetUIContext { get }
    var session: Session { get }
}

extension PaymentSectionController {
    /// The checkout button title, using the custom title from configuration if set,
    /// or falling back to the session-based default ("Pay" or "Confirm").
    var checkoutButtonTitle: String {
        paymentUIContext.checkoutButtonConfiguration.title
            ?? (session.shouldShowPayAsCta
                ? NSLocalizedString("Pay", bundle: .paymentSheet.language(paymentUIContext.language), comment: "checkout button title for one-off payment")
                : NSLocalizedString("Confirm", bundle: .paymentSheet.language(paymentUIContext.language), comment: "checkout button title for recurring payment"))
    }

    func confirmPayment(method: String, _ payment: @escaping () async -> AirwallexPaymentResult) {
        Task { @MainActor in
            if paymentUIContext.isEmbedded {
                if let element = paymentUIContext.paymentElement,
                   !element.notifyProcessingStateChanged(for: method, isProcessing: true) {
                    // Delegate didn't handle it, use default loading indicator
                    context.startLoading(for: section)
                }
                let result = await payment()
                complete(paymentMethod: method, result: result)
            } else {
                paymentUIContext.viewController?.startLoading()
                let result = await payment()
                paymentUIContext.viewController?.stopLoading()
                complete(paymentMethod: method, result: result)
            }
        }
    }

    /// Forwards a terminal payment result to the sheet or embedded element.
    func complete(paymentMethod: String?, result: AirwallexPaymentResult) {
        paymentUIContext.onPaymentResult?(paymentMethod, result)
    }
}
