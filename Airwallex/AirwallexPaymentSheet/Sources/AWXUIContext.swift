//
//  AWXUIContext.swift
//  AirwallexPaymentSheet
//
//  Created by Weiping Li on 2025/4/17.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import Foundation
import UIKit
#if canImport(AirwallexPayment)
import AirwallexCore
import AirwallexPayment
#endif

/// The main UI context for Airwallex payment flows.
///
/// `AWXUIContext` provides a high-level interface for launching pre-built payment flows.
/// It handles the presentation of payment forms, user interactions, and payment processing
/// with minimal integration effort.
///
/// ## Usage
/// ```swift
/// let uiContext = AWXUIContext(context: paymentContext, configuration: configuration)
/// uiContext.launchPaymentSheet(delegate: self, launchStyle: .push)
/// ```
@MainActor
public class AWXUIContext {
    private static let launchType = "hpp"
    public enum LaunchStyle: Int {
        case push
        case present
    }

    /// Defines the layout style for payment method selection.
    public enum PaymentLayout: Int, CaseIterable {
        /// Display payment methods in an expandable accordion layout.
        case accordion
        /// Display payment methods in a tabbed layout.
        case tab

        public var displayName: String {
            switch self {
            case .accordion:
                "accordion"
            case .tab:
                "tab"
            }
        }
    }

    public enum LaunchError: ErrorLoggable {
        case invalidCardBrand(String)
        case invalidViewHierarchy(String)
        case invalidMethodFilter(String)
        case invalidSession(underlyingError: Error)

        // CustomNSError - for objc
        public static var errorDomain: String {
            AWXSDKErrorDomain
        }

        public var errorUserInfo: [String: Any] {
            [NSLocalizedDescriptionKey: errorDescription]
        }

        // LocalizedError - for error.localizedDescription
        var errorDescription: String {
            switch self {
            case .invalidCardBrand(let message):
                return "Invalid card brand: \(message)"
            case .invalidViewHierarchy(let message):
                return "Invalid view hierarchy: \(message)"
            case .invalidMethodFilter(let message):
                return "Invalid method filter: \(message)"
            case .invalidSession(underlyingError: let error):
                return "Invalid session: \(error.localizedDescription)"
            }
        }
        // ErrorLoggable
        public var eventName: String {
            "ui_launch_error"
        }

        public var eventType: String? {
            "payment_validation_failure"
        }
    }

    /// The payment context for this checkout.
    public let context: PaymentContext

    /// Configuration for the payment flow.
    public let configuration: Configuration

    /// Creates a UI context for a checkout.
    /// - Parameters:
    ///   - context: The payment context for this checkout.
    ///   - configuration: Configuration for the payment flow. Defaults to a standard payment sheet.
    public init(context: PaymentContext, configuration: Configuration = Configuration()) {
        self.context = context
        self.configuration = configuration
    }
}

public extension AWXUIContext {

    // MARK: - Launch

    /// Presents the payment sheet from `context.hostViewController`.
    /// - Parameters:
    ///   - delegate: The delegate responsible for handling the payment result.
    ///   - launchStyle: How the payment sheet is presented. Defaults to `.push`.
    func launchPaymentSheet(delegate: AWXPaymentResultDelegate, launchStyle: LaunchStyle = .push) {
        performLaunch(delegate: delegate, launchStyle: launchStyle)
    }

    /// Creates an embedded payment element.
    ///
    /// Validates the session, fetches available payment methods, and returns an element
    /// whose `view` can be added to an existing view hierarchy.
    /// - Parameter delegate: The delegate that receives payment lifecycle callbacks.
    /// - Returns: A configured `AWXPaymentElement` ready to be embedded.
    /// - Throws: `LaunchError` when the configuration or session is invalid, or when payment methods cannot be fetched.
    func createPaymentElement(delegate: AWXPaymentElementDelegate) async throws -> AWXPaymentElement {
        guard configuration.elementType != .component else {
            throw LaunchError.invalidMethodFilter("component element type is not supported")
        }
        try validateSession()
        let methodProvider = try makeMethodProvider(
            isApplePaySelectable: !configuration.applePayButton.showsAsPrimaryButton
        )
        return try await AWXPaymentElement.create(
            methodProvider: methodProvider,
            delegate: delegate,
            configuration: configuration
        )
    }
}

extension AWXUIContext {
    func makeMethodProvider(isApplePaySelectable: Bool = false) throws -> PaymentMethodProvider {
        try validateElementConfiguration()
        switch configuration.resolvedElementType {
        case .paymentSheet:
            return PaymentSheetMethodProvider(
                context: context,
                isApplePaySelectable: isApplePaySelectable,
                paymentMethods: configuration.paymentMethods,
                hidePaymentConsents: configuration.hidePaymentConsents
            )
        case .addCard:
            return SinglePaymentMethodProvider(
                context: context,
                name: AWXCardKey,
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

    func validateElementConfiguration() throws {
        switch configuration.resolvedElementType {
        case .paymentSheet:
            break
        case .addCard:
            try validateCardBrands()
        case .component:
            let name = configuration.paymentMethodName!.trimmed
            if name == AWXCardKey {
                try validateCardBrands()
            }
        }
    }

    func validateCardBrands() throws {
        let brands = configuration.supportedCardBrands
        guard !brands.isEmpty else {
            throw LaunchError.invalidCardBrand("supportedBrands should not be empty for card payment")
        }
        guard Set(brands).isSubset(of: AWXCardBrand.allAvailable) else {
            throw LaunchError.invalidCardBrand("make sure you only include card brands defined in AWXCardBrand")
        }
    }

    func validateSession() throws {
        do {
            try context.session.validate()
        } catch {
            throw LaunchError.invalidSession(underlyingError: error)
        }
    }
}

// MARK: - Private

private extension AWXUIContext {
    
    func performLaunch(delegate: AWXPaymentResultDelegate, launchStyle: LaunchStyle) {
        let hostingVC = context.hostViewController
        let paymentVC = makePaymentViewController(paymentResultDelegate: delegate)
        context.hostViewController = paymentVC
        logLaunchAnalytics()

        do {
            guard let hostingVC else {
                throw LaunchError.invalidViewHierarchy("host view controller is unavailable")
            }
            try validateElementConfiguration()
            try validateSession()
            RiskLogger.log(.transactionInitiated)
            let methodProvider = try makeMethodProvider()
            paymentVC.bind(methodProvider: methodProvider)
            try Self.presentPaymentUI(
                paymentVC,
                from: hostingVC,
                launchStyle: launchStyle
            )
        } catch let error as LaunchError {
            Self.handleLaunchFailure(delegate, error)
        } catch {
            Self.handleLaunchFailure(delegate, .invalidSession(underlyingError: error))
        }
    }

    func makePaymentViewController(paymentResultDelegate: AWXPaymentResultDelegate) -> PaymentViewController {
        let paymentUIContext = PaymentSheetUIContext(
            language: context.session.resolvedPaymentLanguage,
            delegate: paymentResultDelegate
        )
        paymentUIContext.apply(configuration)
        return PaymentViewController(paymentUIContext: paymentUIContext)
    }

    static func presentPaymentUI(_ paymentVC: PaymentViewController,
                                 from hostingVC: UIViewController,
                                 launchStyle: LaunchStyle) throws {
        let paymentUIContext = paymentVC.paymentUIContext
        switch launchStyle {
        case .push:
            guard let nav = hostingVC.navigationController else {
                throw LaunchError.invalidViewHierarchy("hosting view controller is not embeded in navigation controller")
            }
            paymentUIContext.dismissAction = { [weak paymentVC, weak nav] completion in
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
                appearance.backgroundEffect = UIBlurEffect(style: .systemUltraThinMaterial) // Apply blur
                appearance.shadowColor = UIColor.awxColor(.borderDecorative)

                nav.navigationBar.standardAppearance = appearance
                nav.navigationBar.scrollEdgeAppearance = appearance
                nav.navigationBar.compactAppearance = appearance
                nav.navigationBar.compactScrollEdgeAppearance = appearance
                nav.navigationBar.tintColor = UIColor.awxColor(.iconLink)
            }
            paymentUIContext.dismissAction = { [weak nav] completion in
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

    func logLaunchAnalytics() {
        let elementType = configuration.resolvedElementType
        switch elementType {
        case .paymentSheet:
            AnalyticsLogger.bindSession(
                session: context.session,
                extraInfo: [
                    .launchType: Self.launchType,
                    .layout: configuration.layout.displayName
                ]
            )
            AnalyticsLogger.log(action: .paymentLaunched)
        case .addCard, .component:
            let name: String = if elementType == .addCard {
                AWXCardKey
            } else {
                configuration.paymentMethodName?.trimmed ?? "unknown"
            }
            assert(name != "unknown", "configuration.paymentMethodName is required")
            AnalyticsLogger.bindSession(
                session: context.session,
                extraInfo: [
                    .launchType: Self.launchType,
                ]
            )
            AnalyticsLogger.log(
                action: .paymentLaunched,
                extraInfo: [
                    .paymentMethod: name
                ]
            )
        }
    }

    static func handleLaunchFailure(_ paymentResultDelegate: AWXPaymentResultDelegate,
                                    _ error: LaunchError) {
        paymentResultDelegate.paymentViewController(nil, didCompleteWith: .failure, error: error)
        SDKLogger.error("\(error)")
        AnalyticsLogger.log(error: error)
    }
}
