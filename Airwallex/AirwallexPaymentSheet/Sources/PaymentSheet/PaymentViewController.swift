//
//  PaymentViewController.swift
//  Airwallex
//
//  Created by Weiping Li on 2024/12/10.
//  Copyright © 2024 Airwallex. All rights reserved.
//

import Combine
import UIKit
#if canImport(AirwallexPayment)
import AirwallexCore
import AirwallexPayment
#endif

class PaymentViewController: UIViewController {

    /// The originally configured layout, before any fallback logic is applied.
    private(set) var layout: PaymentSheet.Layout

    private let baseConfiguration: PaymentSheet.Configuration

    let uiContext: PaymentSheetUIContext

    /// The merchant result handler, stored separately because `uiContext.onPaymentResult` is replaced with the sheet intercept.
    private let onPaymentResult: PaymentSheet.PaymentResultHandler

    let methodProvider: PaymentMethodProvider
    private let analytics: AnalyticsSession

    init(
        methodProvider: PaymentMethodProvider,
        configuration: PaymentSheet.Configuration,
        onPaymentResult: @escaping PaymentSheet.PaymentResultHandler
    ) {
        let uiContext = PaymentSheetUIContext(
            language: methodProvider.language,
            onPaymentResult: onPaymentResult
        )
        uiContext.apply(configuration)
        self.baseConfiguration = configuration
        self.methodProvider = methodProvider
        self.analytics = methodProvider.context.analytics
        self.uiContext = uiContext
        self.onPaymentResult = onPaymentResult
        self.layout = uiContext.layout
        super.init(nibName: nil, bundle: nil)
        uiContext.viewController = self
        uiContext.onPaymentResult = { [weak self] paymentMethod, result in
            self?.handleSectionResult(paymentMethod: paymentMethod, result)
        }
    }

    func apply(
        _ configuration: PaymentSheet.Configuration,
        language: PaymentLanguage? = nil
    ) {
        layout = configuration.layout
        sectionProvider.configuration = configuration
        uiContext.apply(configuration, language: language)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        Task { @MainActor [uiContext, onPaymentResult, analytics] in
            if uiContext.dismissAction != nil {
                await uiContext.completePaymentSession()
                // this fallback logic handles user cancel payment by navigation stack interactions
                // e.g. screen edge pan gesture
                analytics.log(action: .paymentCanceled)
                onPaymentResult(nil, .cancel)
            }
        }
    }
    
    private(set) lazy var sectionProvider: PaymentSectionProvider = {
        PaymentSectionProvider(
            methodProvider: methodProvider,
            uiContext: uiContext,
            configuration: baseConfiguration,
            showsListTitle: true,
            fallsBackToTabLayoutForSingleMethod: true
        ) { [weak self] in
            self?.collectionViewManager.performUpdates()
        }
    }()

    private(set) lazy var collectionViewManager: CollectionViewManager = {
        let listConfiguration = UICollectionViewCompositionalLayoutConfiguration()
        listConfiguration.interSectionSpacing = 16
        let manager = CollectionViewManager(
            sectionProvider: self,
            listConfiguration: listConfiguration
        )
        return manager
    }()
    
    private lazy var refreshControl: UIRefreshControl = {
        let view = UIRefreshControl()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.addTarget(self, action: #selector(getMethodList(_:)), for: .valueChanged)
        return view
    }()
    
    private var cancellable: AnyCancellable?
    
    override func viewDidLoad() {
        super.viewDidLoad()
        methodProvider.context.analytics.log(pageView: .paymentMethodList)
        setupUI()
        cancellable = methodProvider.updatePublisher.sink { [weak self] type in
            guard let self else { return }
            if case .checkoutLoaded(let response) = type {
                let merged = baseConfiguration.mergingCheckoutResponse(response)
                apply(merged, language: methodProvider.language)
                return
            }
            var animating = self.layout == .accordion
            if case PaymentMethodProviderUpdateType.consentDeleted(_) = type {
                animating = true
            }
            self.collectionViewManager.performUpdates(animatingDifferences: animating)
        }
        getMethodList()
    }
    
    private func setupUI() {
        self.navigationItem.largeTitleDisplayMode = .never
        view.backgroundColor = .awxColor(.backgroundPrimary)
        if navigationController?.viewControllers.first === self {
            let image = UIImage(named: "close", in: .payment)?
                .withTintColor(.awxColor(.iconPrimary), renderingMode: .alwaysTemplate)
            navigationItem.leftBarButtonItem = UIBarButtonItem(
                image: image,
                style: .plain,
                target: self,
                action: #selector(onCloseButtonTapped)
            )
        }
        
        let collectionView = collectionViewManager.collectionView!
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        collectionView.keyboardDismissMode = .interactive
        collectionView.backgroundColor = .awxColor(.backgroundPrimary)
        collectionView.refreshControl = refreshControl
        collectionView.contentInsetAdjustmentBehavior = .scrollableAxes
        
        view.addSubview(collectionView)
        let constraints = [
            collectionView.topAnchor.constraint(equalTo: view.topAnchor),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor)
        ]
        NSLayoutConstraint.activate(constraints)
        
        // dismiss keyboard when user tap on empty space in collection view
        let tap = UITapGestureRecognizer(target: self, action: #selector(onTapGesture))
        tap.delegate = self
        collectionView.addGestureRecognizer(tap)
    }
    
    @objc func onCloseButtonTapped() {
        Task {
            await uiContext.completePaymentSession()
            methodProvider.context.analytics.log(action: .paymentCanceled)
            onPaymentResult(nil, .cancel)
        }
    }
    
    @objc private func getMethodList(_ sender: UIRefreshControl? = nil) {
        Task {
            startLoading()
            do throws(AirwallexError) {
                try await methodProvider.getPaymentMethodTypes()
                stopLoading()
                if let sender {
                    sender.endRefreshing()
                }
            } catch {
                stopLoading()
                sender?.endRefreshing()
                methodProvider.context.analytics.log(error: error)
                showAlert(
                    message: error.localizedDescription,
                    language: uiContext.language
                ) { _ in
                    guard self.methodProvider.methods.isEmpty else {
                        return
                    }
                    Task {
                        await self.uiContext.completePaymentSession()
                        self.onPaymentResult(nil, .failure(error))
                    }
                }
            }
        }
    }
}

extension PaymentViewController {
    /// `.cancel` from 3DS or Apple Pay leaves the sheet open. Every other result dismisses, then calls the merchant handler once.
    func handleSectionResult(paymentMethod: String?, _ result: PaymentResult) {
        if case .cancel = result {
            return
        }
        Task {
            await uiContext.completePaymentSession()
            onPaymentResult(paymentMethod, result)
        }
    }
}

extension PaymentViewController: CollectionViewSectionProvider {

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

extension PaymentViewController: UIGestureRecognizerDelegate {
    
    @objc func onTapGesture() {
        collectionViewManager.collectionView.endEditing(false)
    }
    
    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        let location = gestureRecognizer.location(in: collectionViewManager.collectionView)
        guard let indexPath = collectionViewManager.collectionView.indexPathForItem(at: location) else {
            // not on a cell, begin gesture
            return true
        }
        // Tapped on a cell, do nothing
        return false
    }
}
