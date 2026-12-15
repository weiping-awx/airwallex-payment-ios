//
//  PaymentSheetUIContext.swift
//  AirwallexPaymentSheet
//
//  Created by Weiping Li on 2025/1/28.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import UIKit
#if canImport(AirwallexPayment)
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

    init(language: PaymentLanguage = .english,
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
    private(set) var language: PaymentLanguage

    func apply(
        _ configuration: PaymentSheet.Configuration,
        language: PaymentLanguage? = nil
    ) {
        Palette.tintColor = configuration.appearance.tintColor
        layout = configuration.layout
        applePayButtonConfiguration = configuration.applePayButton
        checkoutButtonConfiguration = configuration.checkoutButton
        autoSaveCardForFuturePayments = configuration.autoSaveCardForFuturePayments
        requiredBillingContactFields = configuration.requiredBillingContactFields
        if let language {
            self.language = language
        }
    }

    /// Whether Apple Pay pinned at top.
    var showsApplePayAsPrimaryButton: Bool {
        applePayButtonConfiguration.showsAsPrimaryButton
    }

    /// Weak reference to the payment element for delegate callbacks (embedded only).
    weak var paymentElement: PaymentElement?

    /// Shared image loader for payment method icons.
    private(set) lazy var imageLoader = ImageLoader()
}

// MARK: - PaymentSectionController Protocol

/// Protocol for section controllers that handle payment checkout.
@MainActor
protocol PaymentSectionController: SectionController where SectionType == PaymentSectionType, ItemType == String {
    var methodProvider: PaymentMethodProvider { get }
    var uiContext: PaymentSheetUIContext { get }
}

extension PaymentSectionController {
    var paymentContext: PaymentContext {
        methodProvider.context
    }

    var analytics: AnalyticsSession {
        paymentContext.analytics
    }

    var session: Session {
        methodProvider.session
    }

    /// Creates the checkout button view model, resolving the title from the merchant configuration,
    /// then the checkout session submit type, and finally the session-based default ("Pay" or "Confirm").
    func makeCheckoutButtonViewModel(checkoutAction: @escaping () -> Void) -> CheckoutButtonCellViewModel {
        CheckoutButtonCellViewModel(
            customTitle: uiContext.checkoutButtonConfiguration.title,
            submitType: uiContext.checkoutButtonConfiguration.submitType,
            showsPayAsCta: session.shouldShowPayAsCta,
            language: uiContext.language,
            checkoutAction: checkoutAction
        )
    }

    func confirmPayment(method: String, _ payment: @escaping () async -> PaymentResult) {
        Task { @MainActor in
            if uiContext.isEmbedded {
                if let element = uiContext.paymentElement,
                   !element.notifyProcessingStateChanged(for: method, isProcessing: true) {
                    // Delegate didn't handle it, use default loading indicator
                    context.startLoading(for: section)
                }
                let result = await payment()
                complete(paymentMethod: method, result: result)
            } else {
                uiContext.viewController?.startLoading()
                let result = await payment()
                uiContext.viewController?.stopLoading()
                complete(paymentMethod: method, result: result)
            }
        }
    }

    /// Forwards a terminal payment result to the sheet or embedded element.
    func complete(paymentMethod: String?, result: PaymentResult) {
        uiContext.onPaymentResult?(paymentMethod, result)
    }
}
