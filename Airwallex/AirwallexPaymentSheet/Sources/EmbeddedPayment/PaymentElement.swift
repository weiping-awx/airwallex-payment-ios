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
///     session: session,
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

    let methodProvider: PaymentMethodProvider
    let uiContext: PaymentSheetUIContext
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
    private(set) var configuration: PaymentSheet.Configuration

    // MARK: - Initialization

    /// Validates the session, fetches available payment methods, and returns an element whose `view` can be added to an existing view hierarchy.
    ///
    /// Throws `AirwallexError` when the session or configuration is invalid, or when payment methods cannot be fetched. The caller does not receive an element in that case.
    public convenience init(
        session: Session,
        configuration: PaymentSheet.Configuration = PaymentSheet.Configuration(),
        delegate: PaymentElementDelegate
    ) async throws(AirwallexError) {
        try await self.init(
            session: session,
            configuration: configuration,
            delegate: delegate,
            apiClient: nil
        )
    }

    /// Loads a checkout session, fetches its method list, and returns an embeddable element.
    ///
    /// Throws when `checkoutToken` is empty, or when the checkout session or its methods cannot be loaded.
    public convenience init(
        checkoutToken: String,
        configuration: PaymentSheet.CheckoutConfiguration = PaymentSheet.CheckoutConfiguration(),
        delegate: PaymentElementDelegate
    ) async throws(AirwallexError) {
        let session = Session(
            checkoutToken: checkoutToken,
            applePayOptions: configuration.applePayOptions
        )
        try await self.init(
            session: session,
            configuration: configuration.makeShellConfiguration(),
            delegate: delegate,
            apiClient: nil
        )
    }

    convenience init(
        session: Session,
        configuration: PaymentSheet.Configuration = PaymentSheet.Configuration(),
        delegate: PaymentElementDelegate,
        apiClient: (any InternalAPIClientProtocol)?
    ) async throws(AirwallexError) {
        let context = PaymentContext(session: session, apiClient: apiClient)
        do throws(AirwallexError) {
            if session.checkoutToken != nil {
                guard session.isCheckoutSession else {
                    throw AirwallexError(
                        code: .invalidCheckoutSession,
                        message: "Checkout token required"
                    )
                }
            } else {
                if case .component = configuration.elementType {
                    throw AirwallexError(
                        code: .invalidConfiguration,
                        message: "component element type is not supported"
                    )
                }
                try session.validate()
            }
            let methodProvider = try PaymentSheet.makeMethodProvider(
                context: context,
                configuration: configuration,
                isApplePayShownAsPrimaryButton: configuration.applePayButton.showsAsPrimaryButton
            )
            try await self.init(
                methodProvider: methodProvider,
                delegate: delegate,
                configuration: configuration
            )
        } catch {
            let failureConfig = session.checkoutSession.map { configuration.mergingCheckoutResponse($0) } ?? configuration
            context.analytics.bindSession(
                session: session,
                extraInfo: Self.launchExtraInfo(for: failureConfig)
            )
            PaymentSheet.logLaunchFailure(error, analytics: context.analytics)
            throw error
        }
    }

    init(
        methodProvider: PaymentMethodProvider,
        delegate: PaymentElementDelegate,
        configuration: PaymentSheet.Configuration = PaymentSheet.Configuration()
    ) async throws(AirwallexError) {
        // 1. Initialize stored properties & UI context
        self.methodProvider = methodProvider
        self.uiContext = PaymentSheetUIContext(language: methodProvider.language)
        self.delegate = delegate
        self.configuration = configuration

        // 2. Configure UI context & views
        self.uiContext.apply(configuration)
        self.uiContext.paymentElement = self
        self.uiContext.onPaymentResult = { [weak self] paymentMethod, result in
            self?.complete(paymentMethod: paymentMethod, result: result)
        }
        let collectionView = collectionViewManager.collectionView!
        collectionView.backgroundColor = .awxColor(.backgroundPrimary)

        // 3. Set up onCheckoutLoaded on method provider
        if let checkoutProvider = methodProvider as? CheckoutSessionMethodProvider {
            installCheckoutLoadHandler(on: checkoutProvider, baseConfiguration: configuration)
        }

        // 4. Load payment methods (triggers onCheckoutLoaded for checkout sessions)
        try await methodProvider.getPaymentMethodTypes()

        // 5. Render UI & subscribe to subsequent updates
        collectionViewManager.performUpdates()
        cancellable = methodProvider.updatePublisher.sink { [weak self] _ in
            self?.collectionViewManager.performUpdates(animatingDifferences: true)
        }

        // 6. Log risk & launch analytics
        RiskLogger.log(.transactionInitiated)
        let context = methodProvider.context
        context.analytics.bindSession(
            session: context.session,
            extraInfo: Self.launchExtraInfo(for: self.configuration)
        )
        context.analytics.log(action: .paymentLaunched)
    }

    func installCheckoutLoadHandler(
        on provider: CheckoutSessionMethodProvider,
        baseConfiguration: PaymentSheet.Configuration
    ) {
        provider.onCheckoutLoaded = { [weak self] response in
            guard let self else { return }
            let merged = baseConfiguration.mergingCheckoutResponse(response)
            self.configuration = merged
            self.uiContext.apply(merged, language: provider.language)
        }
    }

    private static func launchExtraInfo(
        for configuration: PaymentSheet.Configuration
    ) -> [AnalyticEvent.Fields: Any] {
        if configuration.elementType == .addCard {
            return [
                .launchType: Self.launchType,
                .paymentMethod: PaymentMethodKeys.card
            ]
        }
        return [
            .launchType: Self.launchType,
            .showsApplePayAsPrimaryButton: configuration.applePayButton.showsAsPrimaryButton,
            .layout: configuration.layout.rawValue
        ]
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
                return !uiContext.showsApplePayAsPrimaryButton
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
        if uiContext.showsApplePayAsPrimaryButton && methodProvider.isApplePayAvailable {
            sections.append(.applePay)
        }
        if displayMethodTab {
            // horizontal list
            sections.append(.methodList)
        }
        //  display selected payment method
        if let selectedMethodType = methodProvider.selectedMethod {
            if selectedMethodType.name == PaymentMethodKeys.applePay && !uiContext.showsApplePayAsPrimaryButton {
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
        if uiContext.showsApplePayAsPrimaryButton && methodProvider.isApplePayAvailable {
            sections.append(.applePay)
        }

        // Exclude Apple Pay from accordion list when prioritized
        let excludeApplePay = uiContext.showsApplePayAsPrimaryButton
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
                uiContext: uiContext
            )
            return controller.anySectionController()
        case .applePay:
            let controller = ApplePaySectionController(
                session: methodProvider.session,
                methodType: methodProvider.applePayMethodType!,
                methodProvider: methodProvider,
                uiContext: uiContext
            )
            return controller.anySectionController()
        case .cardPaymentConsent:
            let controller = CardPaymentConsentSectionController(
                methodType: methodProvider.method(named: PaymentMethodKeys.card)!,
                methodProvider: methodProvider,
                uiContext: uiContext,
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
                uiContext: uiContext,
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
                uiContext: uiContext
            )
            return controller.anySectionController()
        case .accordion(let position):
            let controller = AccordionSectionController(
                position: position,
                methodProvider: methodProvider,
                uiContext: uiContext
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
