//
//  PaymentElement.swift
//  AirwallexPaymentSheet
//
//  Created by Weiping Li on 2025/1/5.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import Combine
import UIKit
#if canImport(AirwallexPayment)
import AirwallexCore
import AirwallexPayment
#endif

/// An embeddable payment element that can be added to any view hierarchy.
///
/// `PaymentElement` provides a flexible way to integrate Airwallex payment UI into your app.
/// Unlike `PaymentSheet.present` which presents a full payment sheet as a view controller,
/// `PaymentElement` returns a `UIView` that you can embed in your own view hierarchy.
///
/// ## Usage
/// ```swift
/// var configuration = PaymentSheet.Configuration()
/// configuration.layout = .accordion
///
/// let element = try await PaymentElement(
///     context: context,
///     configuration: configuration,
///     delegate: self
/// )
/// containerView.addSubview(element.view)
/// ```
///
/// ## Important Notes
/// - The embedded view requires Auto Layout constraints for proper sizing
/// - The view's height updates automatically based on content
/// - Keyboard handling is the host app's responsibility
@MainActor
public final class PaymentElement {

    private static let launchType = "embedded_element"

    /// The embeddable view containing the payment UI.
    ///
    /// Add this view to your view hierarchy using Auto Layout constraints.
    /// The view's height will update automatically based on its content.
    public var view: UIView { embeddedView }

    /// The delegate that receives payment lifecycle callbacks.
    public weak var delegate: PaymentElementDelegate?

    // MARK: - Private Properties

    private let methodProvider: PaymentMethodProvider
    let paymentUIContext: PaymentSheetUIContext
    private lazy var collectionViewManager: CollectionViewManager = {
        let listConfiguration = UICollectionViewCompositionalLayoutConfiguration()
        listConfiguration.interSectionSpacing = 16
        let manager = CollectionViewManager(
            sectionProvider: self,
            listConfiguration: listConfiguration
        )
        return manager
    }()
    private lazy var embeddedView: EmbeddedPaymentView = {
        EmbeddedPaymentView(collectionView: collectionViewManager.collectionView)
    }()
    private var cancellable: AnyCancellable?
    private var preferConsentPayment = true
    private let configuration: PaymentSheet.Configuration

    // MARK: - Initialization

    /// Validates the session, fetches available payment methods, and returns an element whose `view` can be added to an existing view hierarchy.
    ///
    /// Throws `PaymentSheet.LaunchError` when the session or configuration is invalid, or when payment methods cannot be fetched. The caller does not receive an element in that case.
    public convenience init(
        context: PaymentContext,
        configuration: PaymentSheet.Configuration = PaymentSheet.Configuration(),
        delegate: PaymentElementDelegate
    ) async throws {
        do {
            guard !context.session.isCheckoutSession else {
                throw PaymentSheet.LaunchError.invalidSession(
                    underlyingError: Session.ValidationError.invalidCheckoutSession(
                        "Checkout session must use the checkout initializer"
                    )
                )
            }
            guard configuration.elementType != .component else {
                throw PaymentSheet.LaunchError.invalidMethodFilter("component element type is not supported")
            }
            try PaymentSheet.validateSession(context.session)
            let methodProvider = try PaymentSheet.makeMethodProvider(
                context: context,
                configuration: configuration,
                isApplePayShownAsPrimaryButton: configuration.applePayButton.showsAsPrimaryButton
            )
            try await methodProvider.getPaymentMethodTypes()
            self.init(methodProvider: methodProvider, delegate: delegate, configuration: configuration)
        } catch let error as PaymentSheet.LaunchError {
            PaymentSheet.logLaunchFailure(error)
            throw error
        } catch {
            let launchError = PaymentSheet.LaunchError.invalidSession(underlyingError: error)
            PaymentSheet.logLaunchFailure(launchError)
            throw launchError
        }
    }

    /// Loads a checkout session, fetches its method list, and returns an embeddable element.
    ///
    /// Throws when the session has no checkout token, or when the checkout session or its methods cannot be loaded.
    public convenience init(
        checkoutContext: PaymentContext,
        configuration: PaymentSheet.CheckoutConfiguration = PaymentSheet.CheckoutConfiguration(),
        delegate: PaymentElementDelegate
    ) async throws {
        guard checkoutContext.session.isCheckoutSession else {
            let error = PaymentSheet.LaunchError.invalidSession(
                underlyingError: Session.ValidationError.invalidCheckoutSession("Checkout token required")
            )
            PaymentSheet.logLaunchFailure(error)
            throw error
        }
        do {
            let methodProvider = CheckoutSessionMethodProvider(
                context: checkoutContext,
                isApplePayShownAsPrimaryButton: configuration.applePayButton.showsAsPrimaryButton,
                hidePaymentConsents: configuration.hidePaymentConsents
            )
            try await methodProvider.getPaymentMethodTypes()
            try PaymentSheet.validateSession(checkoutContext.session)
            guard let response = checkoutContext.session.checkoutSession else {
                throw PaymentSheet.LaunchError.invalidSession(
                    underlyingError: Session.ValidationError.invalidCheckoutSession(
                        "Checkout session has not been loaded"
                    )
                )
            }
            self.init(
                methodProvider: methodProvider,
                delegate: delegate,
                configuration: configuration.makeSheetConfiguration(from: response)
            )
        } catch let error as PaymentSheet.LaunchError {
            PaymentSheet.logLaunchFailure(error)
            throw error
        } catch {
            let launchError = PaymentSheet.LaunchError.invalidSession(underlyingError: error)
            PaymentSheet.logLaunchFailure(launchError)
            throw launchError
        }
    }

    init(
        methodProvider: PaymentMethodProvider,
        delegate: PaymentElementDelegate,
        configuration: PaymentSheet.Configuration = PaymentSheet.Configuration()
    ) {
        self.methodProvider = methodProvider
        self.paymentUIContext = PaymentSheetUIContext(language: methodProvider.language)
        self.delegate = delegate
        self.configuration = configuration

        self.paymentUIContext.apply(configuration)
        self.paymentUIContext.paymentElement = self
        self.paymentUIContext.onPaymentResult = { [weak self] paymentMethod, result in
            self?.complete(paymentMethod: paymentMethod, result: result)
        }

        // Configure collection view
        let collectionView = collectionViewManager.collectionView!
        collectionView.backgroundColor = .awxColor(.backgroundPrimary)

        // Subscribe to method provider updates
        cancellable = methodProvider.updatePublisher.sink { [weak self] _ in
            self?.collectionViewManager.performUpdates(animatingDifferences: true)
        }
        // Risk event
        RiskLogger.log(.transactionInitiated)

        // Analytics
        let extraInfo: [AnalyticEvent.Fields: Any] = if configuration.elementType == .addCard {
            [.launchType: Self.launchType,
             .paymentMethod: PaymentMethodKeys.card]
        } else {
            [.launchType: Self.launchType,
             .showsApplePayAsPrimaryButton: configuration.applePayButton.showsAsPrimaryButton,
             .layout: configuration.layout.displayName]
        }
        AnalyticsLogger.bindSession(session: methodProvider.context.session, extraInfo: extraInfo)
        AnalyticsLogger.log(action: .paymentLaunched)

        // Trigger initial data load
        collectionViewManager.performUpdates()
    }
}

// MARK: - CollectionViewSectionProvider

extension PaymentElement: CollectionViewSectionProvider {

    private var displayMethodTab: Bool {
        // Not needed for `addCard` element
        if configuration.elementType == .addCard {
            return false
        }

        // Not needed for accordion layout
        if configuration.layout == .accordion {
            return false
        }

        // `standard` element: tab layout with a single payment method.
        if methodProvider.methods.count == 1 {
            // Single payment method available
            let methodName = methodProvider.selectedMethod?.name ?? ""
            // hide method tab when only apple pay or add card available
            switch methodName {
            case PaymentMethodKeys.applePay:
                return !paymentUIContext.showsApplePayAsPrimaryButton
            case PaymentMethodKeys.card:
                return !methodProvider.consents.isEmpty
            default:
                return true
            }
        } else if methodProvider.methods.count == 0 {
            // never expected, should have thrown an error during creation
            return false
        } else {
            // Display payment method tab when multiple payment methods are available
            return true
        }
    }

    private func sectionsForTabLayout() -> [PaymentSectionType] {
        var sections = [PaymentSectionType]()
        if paymentUIContext.showsApplePayAsPrimaryButton && methodProvider.isApplePayAvailable {
            sections.append(.applePay)
        }
        if displayMethodTab {
            // horizontal list
            sections.append(.methodList)
        }
        //  display selected payment method
        if let selectedMethodType = methodProvider.selectedMethod {
            if selectedMethodType.name == PaymentMethodKeys.applePay && !paymentUIContext.showsApplePayAsPrimaryButton {
                // Apple Pay selected from tab list (only when not prioritized)
                sections.append(.applePay)
            } else if selectedMethodType.name == PaymentMethodKeys.card {
                if preferConsentPayment && !methodProvider.consents.isEmpty {
                    sections.append(.cardPaymentConsent)
                } else {
                    sections.append(.cardPaymentNew)
                }
            } else if selectedMethodType.hasSchema {
                sections.append(.schemaPayment(selectedMethodType.name))
            }
        }
        return sections
    }
    
    private func sectionsForAccordionLayout() -> [PaymentSectionType] {
        var sections = [PaymentSectionType]()

        // When Apple Pay is prioritized, show it at top before accordion sections
        if paymentUIContext.showsApplePayAsPrimaryButton && methodProvider.isApplePayAvailable {
            sections.append(.applePay)
        }

        // Exclude Apple Pay from accordion list when prioritized
        let excludeApplePay = paymentUIContext.showsApplePayAsPrimaryButton
        if !methodProvider.methodsForAccordionPosition(.top, excludeApplePay: excludeApplePay).isEmpty {
            sections.append(.accordion(.top))
        }

        if let selectedMethodType = methodProvider.selectedMethod {
            if selectedMethodType.name == PaymentMethodKeys.applePay && !excludeApplePay {
                // Apple Pay selected from accordion (only when not prioritized)
                sections.append(.applePay)
            } else if selectedMethodType.name == PaymentMethodKeys.card {
                if preferConsentPayment && !methodProvider.consents.isEmpty {
                    sections.append(.cardPaymentConsent)
                } else {
                    sections.append(.cardPaymentNew)
                }
            } else if selectedMethodType.hasSchema {
                sections.append(.schemaPayment(selectedMethodType.name))
            }
        }

        if !methodProvider.methodsForAccordionPosition(.bottom, excludeApplePay: excludeApplePay).isEmpty {
            sections.append(.accordion(.bottom))
        }
        return sections
    }
    
    func sections() -> [PaymentSectionType] {
        // For card element type, only show new card payment (no consents, no method list)
        if configuration.elementType == .addCard {
            return [.cardPaymentNew]
        }

        switch configuration.layout {
        case .tab:
            return sectionsForTabLayout()
        case .accordion:
            return sectionsForAccordionLayout()
        }
    }

    func sectionController(for section: PaymentSectionType) -> AnySectionController<PaymentSectionType, String> {
        switch section {
        case .methodList:
            let controller = PaymentMethodTabSectionController(
                methodProvider: methodProvider,
                paymentUIContext: paymentUIContext
            )
            return controller.anySectionController()
        case .applePay:
            let controller = ApplePaySectionController(
                session: methodProvider.session,
                methodType: methodProvider.applePayMethodType!,
                methodProvider: methodProvider,
                paymentUIContext: paymentUIContext
            )
            return controller.anySectionController()
        case .cardPaymentConsent:
            let controller = CardPaymentConsentSectionController(
                methodType: methodProvider.method(named: PaymentMethodKeys.card)!,
                methodProvider: methodProvider,
                paymentUIContext: paymentUIContext,
                addNewCardAction: { [weak self] in
                    guard let self else { return }
                    self.preferConsentPayment = false
                    self.collectionViewManager.performUpdates(animatingDifferences: true)
                }
            )
            return controller.anySectionController()
        case .cardPaymentNew:
            let controller = NewCardPaymentSectionController(
                cardPaymentMethod: methodProvider.method(named: PaymentMethodKeys.card)!,
                methodProvider: methodProvider,
                paymentUIContext: paymentUIContext,
                switchToConsentPaymentAction: { [weak self] in
                    guard let self else { return }
                    self.preferConsentPayment = true
                    self.collectionViewManager.performUpdates(animatingDifferences: true)
                }
            )
            return controller.anySectionController()
        case .schemaPayment(let name):
            let controller = SchemaPaymentSectionController(
                methodType: methodProvider.method(named: name)!,
                methodProvider: methodProvider,
                paymentUIContext: paymentUIContext
            )
            return controller.anySectionController()
        case .accordion(let position):
            let controller = AccordionSectionController(
                position: position,
                methodProvider: methodProvider,
                paymentUIContext: paymentUIContext
            )
            return controller.anySectionController()
        default:
            SDKLogger.error("section not expected: \(section)")
            let layoutSize = NSCollectionLayoutSize(
                widthDimension: .fractionalWidth(1.0),
                heightDimension: .absolute(1.0)
            )
            let item = NSCollectionLayoutItem(layoutSize: layoutSize)
            let group = NSCollectionLayoutGroup.horizontal(layoutSize: layoutSize, subitems: [item])
            let sectionLayout = NSCollectionLayoutSection(group: group)
            
            let controller = SimpleSectionController(
                section: PaymentSectionType.listTitle,
                item: UUID().uuidString,
                layout: sectionLayout
            ) { _, _, _ in
                return UICollectionViewCell()
            }
            return controller.anySectionController()
        }
    }

    func listBoundaryItemProviders() -> [BoundarySupplementaryItemProvider]? {
        return nil
    }
}

extension PaymentElement {
    func complete(paymentMethod: String?, result: PaymentResult) {
        collectionViewManager.context.stopLoading()
        notifyProcessingStateChanged(for: paymentMethod, isProcessing: false)
        delegate?.paymentElement(self, didCompleteWith: paymentMethod, result: result)
    }
}

// MARK: - Processing State Notification

extension PaymentElement {
    /// Notifies the delegate about payment processing state changes.
    ///
    /// Returns the delegate's result. The default implementation returns `false`, so the caller can fall back to the SDK loading indicator.
    ///
    /// - Parameters:
    ///   - paymentMethod: The name of the payment method being processed.
    ///   - isProcessing: `true` when processing starts, `false` when it ends.
    /// - Returns: `true` if the delegate handled the notification, `false` if fallback is needed.
    @discardableResult
    func notifyProcessingStateChanged(for paymentMethod: String?, isProcessing: Bool) -> Bool {
        delegate?.paymentElement(
            self,
            onProcessingStateChangedFor: paymentMethod,
            isProcessing: isProcessing
        ) ?? false
    }

    func notifyValidationFailed(
        for paymentMethod: String?,
        invalidInputView: UIView
    ) {
        delegate?.paymentElement(
            self,
            validationFailedFor: paymentMethod,
            invalidInputView: invalidInputView
        )
    }
}
