//
//  PaymentSheet.swift
//  AirwallexPaymentSheet
//
//  Created by Weiping Li on 2025/4/17.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import Foundation
import UIKit
#if canImport(AirwallexPayment)
import AirwallexCore
@_exported import AirwallexPayment
#endif

/// Presents the Airwallex payment sheet for one checkout.
///
/// ## Usage
/// ```swift
/// let sheet = try PaymentSheet(session: session, configuration: configuration) { paymentMethod, result in }
/// try sheet.launch(from: self, style: .push)
/// ```
@MainActor
public final class PaymentSheet {
    private static let launchType = "hpp"

    /// Payment result handler. `paymentMethod` is the method name, or `nil` when the sheet finishes without one.
    public typealias PaymentResultHandler = (_ paymentMethod: String?, _ result: PaymentResult) -> Void

    public let context: PaymentContext
    public private(set) var configuration: Configuration
    private let checkoutConfiguration: CheckoutConfiguration?
    private let onPaymentResult: PaymentResultHandler
    private var isPresented = false

    /// Creates a payment sheet for an intent session.
    ///
    /// Throws when `session` is a checkout session.
    public convenience init(
        session: Session,
        configuration: Configuration = Configuration(),
        onPaymentResult: @escaping PaymentResultHandler
    ) throws(AirwallexError) {
        let context = PaymentContext(session: session)
        guard !session.isCheckoutSession else {
            let error = AirwallexError(
                code: .invalidCheckoutSession,
                message: "Checkout session must use the checkout initializer"
            )
            Self.logLaunchFailure(error, analytics: context.analytics)
            throw error
        }
        self.init(
            paymentContext: context,
            configuration: configuration,
            checkoutConfiguration: nil,
            onPaymentResult: onPaymentResult
        )
    }

    /// Creates a payment sheet for a checkout session.
    ///
    /// The payer response is loaded when the sheet fetches payment methods.
    /// Throws when `checkoutToken` is empty.
    public convenience init(
        checkoutToken: String,
        configuration: CheckoutConfiguration = CheckoutConfiguration(),
        onPaymentResult: @escaping PaymentResultHandler
    ) throws(AirwallexError) {
        let context = PaymentContext(
            checkoutToken: checkoutToken,
            applePayOptions: configuration.applePayOptions
        )
        guard context.session.isCheckoutSession else {
            let error = AirwallexError(
                code: .invalidCheckoutSession,
                message: "Checkout token required"
            )
            Self.logLaunchFailure(error, analytics: context.analytics)
            throw error
        }
        self.init(
            paymentContext: context,
            configuration: configuration.makeShellConfiguration(),
            checkoutConfiguration: configuration,
            onPaymentResult: onPaymentResult
        )
    }

    private init(
        paymentContext: PaymentContext,
        configuration: Configuration,
        checkoutConfiguration: CheckoutConfiguration?,
        onPaymentResult: @escaping PaymentResultHandler
    ) {
        self.context = paymentContext
        self.configuration = configuration
        self.checkoutConfiguration = checkoutConfiguration
        self.onPaymentResult = onPaymentResult
    }

    /// Launches the payment sheet from `hostViewController`, or falls back to the top-most view controller when `nil`.
    ///
    /// A problem that prevents the sheet from appearing throws `AirwallexError` and does not call
    /// the payment result handler. A second call, while this sheet is on screen, throws
    /// `AirwallexError` with `.alreadyPresented` and leaves the visible sheet alone.
    public func launch(
        from hostViewController: UIViewController? = nil,
        style: LaunchStyle = .present
    ) throws(AirwallexError) {
        do throws(AirwallexError) {
            if isPresented {
                throw AirwallexError(
                    code: .alreadyPresented,
                    message: "PaymentSheet has already been presented."
                )
            }
            guard let host = hostViewController ?? UIViewController.topMost else {
                throw AirwallexError(
                    code: .invalidViewHierarchy,
                    message: "no view controller is available to launch the payment sheet"
                )
            }
            Palette.tintColor = configuration.appearance.tintColor
            let elementType = configuration.resolvedElementType
            try Self.validateElementConfiguration(configuration, elementType: elementType)
            if checkoutConfiguration == nil {
                try context.session.validate()
            }
            let merchantHandler = onPaymentResult
            let context = context
            let wrappedResult: PaymentResultHandler = { [weak self] paymentMethod, result in
                self?.isPresented = false
                context.hostViewController = nil
                merchantHandler(paymentMethod, result)
            }
            let methodProvider = try Self.makeMethodProvider(
                context: context,
                configuration: configuration,
                elementType: elementType
            )
            let paymentVC = PaymentViewController(
                methodProvider: methodProvider,
                configuration: configuration,
                onPaymentResult: wrappedResult
            )
            if let checkoutProvider = methodProvider as? CheckoutSessionMethodProvider {
                installCheckoutLoadHandler(on: checkoutProvider, paymentViewController: paymentVC)
            }
            try presentPaymentUI(paymentVC, from: host, style: style)
            RiskLogger.log(.transactionInitiated)
            logLaunchAnalytics(session: context.session, elementType: elementType)
            context.hostViewController = paymentVC
            isPresented = true
        } catch {
            Self.logLaunchFailure(error, analytics: context.analytics)
            throw error
        }
    }
}

extension PaymentSheet {
    func installCheckoutLoadHandler(
        on provider: CheckoutSessionMethodProvider,
        paymentViewController: PaymentViewController? = nil
    ) {
        guard let checkoutConfiguration else { return }
        provider.onCheckoutLoaded = { [weak self, weak paymentViewController] response in
            guard let self else { return }
            let merged = checkoutConfiguration.makeSheetConfiguration(from: response)
            self.configuration = merged
            paymentViewController?.apply(merged)
        }
    }

    static func makeMethodProvider(
        context: PaymentContext,
        configuration: Configuration,
        elementType: ElementType? = nil,
        isApplePayShownAsPrimaryButton: Bool = true
    ) throws(AirwallexError) -> PaymentMethodProvider {
        if context.session.isCheckoutSession {
            return CheckoutSessionMethodProvider(
                context: context,
                isApplePayShownAsPrimaryButton: isApplePayShownAsPrimaryButton,
                hidePaymentConsents: configuration.hidePaymentConsents
            )
        }
        let elementType = elementType ?? configuration.resolvedElementType
        try validateElementConfiguration(configuration, elementType: elementType)
        switch elementType {
        case .paymentSheet:
            return PaymentSheetMethodProvider(
                context: context,
                isApplePayShownAsPrimaryButton: isApplePayShownAsPrimaryButton,
                paymentMethods: configuration.paymentMethods,
                hidePaymentConsents: configuration.hidePaymentConsents
            )
        case .addCard:
            return SinglePaymentMethodProvider(
                context: context,
                name: PaymentMethodKeys.card,
                supportedCardBrands: configuration.supportedCardBrands
            )
        case .component:
            let name = configuration.paymentMethodName!.trimmed
            return SinglePaymentMethodProvider(
                context: context,
                name: name,
                supportedCardBrands: configuration.supportedCardBrands
            )
        }
    }

    static func validateElementConfiguration(
        _ configuration: Configuration,
        elementType: ElementType
    ) throws(AirwallexError) {
        switch elementType {
        case .paymentSheet:
            break
        case .addCard:
            try validateCardBrands(configuration.supportedCardBrands)
        case .component:
            let name = configuration.paymentMethodName!.trimmed
            if name == PaymentMethodKeys.card {
                try validateCardBrands(configuration.supportedCardBrands)
            }
        }
    }

    static func validateCardBrands(_ brands: [CardBrand]) throws(AirwallexError) {
        guard !brands.isEmpty else {
            throw AirwallexError(
                code: .invalidConfiguration,
                message: "supportedBrands should not be empty for card payment"
            )
        }
        guard Set(brands).isSubset(of: CardBrand.allAvailable) else {
            throw AirwallexError(
                code: .invalidConfiguration,
                message: "make sure you only include card brands defined in CardBrand"
            )
        }
    }

    static func logLaunchFailure(_ error: AirwallexError, analytics: AnalyticsSession) {
        analytics.log(error: error)
    }
}

private extension PaymentSheet {
    func presentPaymentUI(
        _ paymentVC: PaymentViewController,
        from hostingVC: UIViewController,
        style: LaunchStyle
    ) throws(AirwallexError) {
        let uiContext = paymentVC.uiContext
        switch style {
        case .push:
            guard let nav = hostingVC.navigationController else {
                throw AirwallexError(
                    code: .invalidViewHierarchy,
                    message: "hosting view controller is not embeded in navigation controller"
                )
            }
            uiContext.dismissAction = { [weak paymentVC, weak nav] completion in
                guard let paymentVC, let nav else {
                    completion()
                    return
                }
                defer {
                    if let coordinator = paymentVC.transitionCoordinator {
                        coordinator.animate(alongsideTransition: nil) { _ in completion() }
                    } else {
                        completion()
                    }
                }
                guard let index = nav.viewControllers.firstIndex(of: paymentVC),
                      let targetVC = nav.viewControllers[safe: index - 1] else {
                    nav.popViewController(animated: true)
                    return
                }
                nav.popToViewController(targetVC, animated: true)
            }
            nav.pushViewController(paymentVC, animated: true)
        case .present:
            let nav = UINavigationController(rootViewController: paymentVC)
            if #unavailable(iOS 26) {
                let appearance = UINavigationBarAppearance()
                appearance.configureWithDefaultBackground()
                appearance.backgroundEffect = UIBlurEffect(style: .systemUltraThinMaterial)
                appearance.shadowColor = UIColor.awxColor(.borderDecorative)

                nav.navigationBar.standardAppearance = appearance
                nav.navigationBar.scrollEdgeAppearance = appearance
                nav.navigationBar.compactAppearance = appearance
                nav.navigationBar.compactScrollEdgeAppearance = appearance
                nav.navigationBar.tintColor = UIColor.awxColor(.iconLink)
            }
            uiContext.dismissAction = { [weak nav] completion in
                guard let nav else {
                    completion()
                    return
                }
                nav.dismiss(animated: true) {
                    completion()
                }
            }
            hostingVC.present(nav, animated: true)
        }
    }

    func logLaunchAnalytics(session: Session, elementType: ElementType) {
        switch elementType {
        case .paymentSheet:
            context.analytics.bindSession(
                session: session,
                extraInfo: [
                    .launchType: Self.launchType,
                    .layout: configuration.layout.displayName
                ]
            )
            context.analytics.log(action: .paymentLaunched)
        case .addCard, .component:
            let name: String = if elementType == .addCard {
                PaymentMethodKeys.card
            } else {
                configuration.paymentMethodName?.trimmed ?? "unknown"
            }
            assert(name != "unknown", "configuration.paymentMethodName is required")
            context.analytics.bindSession(
                session: session,
                extraInfo: [
                    .launchType: Self.launchType,
                ]
            )
            context.analytics.log(
                action: .paymentLaunched,
                extraInfo: [
                    .paymentMethod: name
                ]
            )
        }
    }
}
