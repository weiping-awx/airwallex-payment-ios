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
/// AWXUIContext.launchPayment(
///     from: viewController,
///     context: paymentContext,
///     configuration: configuration
/// )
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
}

public extension AWXUIContext {

    // MARK: - Launch with Configuration

    /// Launches the Airwallex payment UI using a configuration object.
    /// - Parameters:
    ///   - hostingVC: The view controller that launches the payment UI and also acts as the `AWXPaymentResultDelegate`.
    ///   - context: The payment context for this checkout.
    ///   - configuration: Configuration for the payment flow.
    @MainActor static func launchPayment(from hostingVC: UIViewController & AWXPaymentResultDelegate,
                                         context: PaymentContext,
                                         configuration: Configuration) {
        performLaunch(
            from: hostingVC,
            context: context,
            paymentResultDelegate: hostingVC,
            configuration: configuration
        )
    }

    /// Launches the Airwallex payment UI using a configuration object.
    /// - Parameters:
    ///   - hostingVC: The view controller that launches the payment UI.
    ///   - context: The payment context for this checkout.
    ///   - paymentResultDelegate: The delegate responsible for handling the payment result.
    ///   - configuration: Configuration for the payment flow.
    @MainActor static func launchPayment(from hostingVC: UIViewController,
                                         context: PaymentContext,
                                         paymentResultDelegate: AWXPaymentResultDelegate,
                                         configuration: Configuration) {
        performLaunch(
            from: hostingVC,
            context: context,
            paymentResultDelegate: paymentResultDelegate,
            configuration: configuration
        )
    }

    /// Creates an embedded payment element.
    ///
    /// Validates the session, fetches available payment methods, and returns an element
    /// whose `view` can be added to an existing view hierarchy.
    /// - Parameters:
    ///   - context: The payment context for this checkout.
    ///   - delegate: The delegate that receives payment lifecycle callbacks.
    ///   - configuration: Configuration for the payment element.
    /// - Returns: A configured `AWXPaymentElement` ready to be embedded.
    /// - Throws: `LaunchError` when the configuration or session is invalid, or when payment methods cannot be fetched.
    @MainActor static func createPaymentElement(context: PaymentContext,
                                                delegate: AWXPaymentElementDelegate,
                                                configuration: Configuration = Configuration()) async throws -> AWXPaymentElement {
        guard configuration.elementType != .component else {
            throw LaunchError.invalidMethodFilter("component element type is not supported")
        }
        try validateSession(context.session)
        let methodProvider = try makeMethodProvider(
            context: context,
            configuration: configuration,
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
    static func makeMethodProvider(context: PaymentContext,
                                   configuration: Configuration,
                                   elementType: ElementType? = nil,
                                   isApplePaySelectable: Bool = false) throws -> PaymentMethodProvider {
        let elementType = elementType ?? configuration.resolvedElementType
        try validateElementConfiguration(configuration, elementType: elementType)
        switch elementType {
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

    static func validateElementConfiguration(_ configuration: Configuration, elementType: ElementType) throws {
        switch elementType {
        case .paymentSheet:
            break
        case .addCard:
            try validateCardBrands(configuration.supportedCardBrands)
        case .component:
            let name = configuration.paymentMethodName!.trimmed
            if name == AWXCardKey {
                try validateCardBrands(configuration.supportedCardBrands)
            }
        }
    }

    static func validateCardBrands(_ brands: [AWXCardBrand]) throws {
        guard !brands.isEmpty else {
            throw LaunchError.invalidCardBrand("supportedBrands should not be empty for card payment")
        }
        guard Set(brands).isSubset(of: AWXCardBrand.allAvailable) else {
            throw LaunchError.invalidCardBrand("make sure you only include card brands defined in AWXCardBrand")
        }
    }

    static func validateSession(_ session: Session) throws {
        do {
            try session.validate()
        } catch {
            throw LaunchError.invalidSession(underlyingError: error)
        }
    }
}

// MARK: - Private

private extension AWXUIContext {
    
    static func performLaunch(from hostingVC: UIViewController,
                              context: PaymentContext,
                              paymentResultDelegate: AWXPaymentResultDelegate,
                              configuration: Configuration) {
        let elementType = resolvedElementType(for: configuration)
        let paymentVC = makePaymentViewController(
            session: context.session,
            paymentResultDelegate: paymentResultDelegate,
            configuration: configuration
        )
        context.hostViewController = paymentVC
        logLaunchAnalytics(
            session: context.session,
            configuration: configuration,
            elementType: elementType
        )

        do {
            try validateElementConfiguration(configuration, elementType: elementType)
            try validateSession(context.session)
            RiskLogger.log(.transactionInitiated)
            let methodProvider = try makeMethodProvider(
                context: context,
                configuration: configuration,
                elementType: elementType
            )
            paymentVC.bind(methodProvider: methodProvider)
            try presentPaymentUI(
                paymentVC,
                from: hostingVC,
                configuration: configuration
            )
        } catch let error as LaunchError {
            handleLaunchFailure(
                paymentResultDelegate,
                error
            )
        } catch {
            handleLaunchFailure(
                paymentResultDelegate,
                .invalidSession(underlyingError: error)
            )
        }
    }
    static func resolvedElementType(for configuration: Configuration) -> ElementType {
        configuration.resolvedElementType
    }

    static func makePaymentViewController(
        session: Session,
        paymentResultDelegate: AWXPaymentResultDelegate,
        configuration: Configuration
    ) -> PaymentViewController {
        let paymentUIContext = PaymentSheetUIContext(
            language: session.resolvedPaymentLanguage,
            delegate: paymentResultDelegate
        )
        paymentUIContext.apply(configuration)
        return PaymentViewController(paymentUIContext: paymentUIContext)
    }

    @MainActor static func presentPaymentUI(_ paymentVC: PaymentViewController,
                                            from hostingVC: UIViewController,
                                            configuration: Configuration) throws {
        let paymentUIContext = paymentVC.paymentUIContext
        switch configuration.launchStyle {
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

    static func logLaunchAnalytics(session: Session,
                                   configuration: Configuration,
                                   elementType: ElementType) {
        switch elementType {
        case .paymentSheet:
            AnalyticsLogger.bindSession(
                session: session,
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
                session: session,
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
