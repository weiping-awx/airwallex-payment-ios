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
    private(set) lazy var sectionProvider: PaymentSectionProvider = {
        PaymentSectionProvider(
            methodProvider: methodProvider,
            uiContext: uiContext,
            configuration: configuration,
            showsListTitle: false,
            fallsBackToTabLayoutForSingleMethod: false
        ) { [weak self] in
            self?.collectionViewManager.performUpdates(animatingDifferences: true)
        }
    }()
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
                configuration: configuration
            )
            try await self.init(
                methodProvider: methodProvider,
                delegate: delegate,
                configuration: configuration
            )
        } catch {
            context.analytics.bindSession(
                session: session,
                extraInfo: Self.launchExtraInfo(for: configuration)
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

        // 3. Subscribe to updates & load payment methods
        cancellable = methodProvider.updatePublisher.sink { [weak self] type in
            guard let self else { return }
            if case .checkoutLoaded(let response) = type {
                let merged = configuration.mergingCheckoutResponse(response)
                self.configuration = merged
                self.sectionProvider.configuration = merged
                uiContext.apply(merged, language: methodProvider.language)
                return
            }
            collectionViewManager.performUpdates(animatingDifferences: true)
        }
        try await methodProvider.getPaymentMethodTypes()

        // 4. Log risk & launch analytics
        RiskLogger.log(.transactionInitiated)
        let context = methodProvider.context
        context.analytics.bindSession(
            session: context.session,
            extraInfo: Self.launchExtraInfo(for: self.configuration)
        )
        context.analytics.log(action: .paymentLaunched)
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

    func sections() -> [PaymentSectionType] {
        sectionProvider.sections()
    }

    func sectionController(for section: PaymentSectionType) -> AnySectionController<PaymentSectionType, String> {
        sectionProvider.sectionController(for: section)
    }

    func listBoundaryItemProviders() -> [BoundarySupplementaryItemProvider]? {
        sectionProvider.listBoundaryItemProviders()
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
