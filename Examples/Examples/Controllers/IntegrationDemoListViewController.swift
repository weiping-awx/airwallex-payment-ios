//
//  IntegrationDemoListViewController.swift
//  Examples
//
//  Created by Weiping Li on 2025/1/21.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import Airwallex
import Combine
import UIKit

class IntegrationDemoListViewController: UIViewController {

    struct ActionViewModel {
        let title: String
        let action: () -> Void
    }

    // MARK: - Abstract Properties (subclasses must override)

    var pageTitle: String {
        fatalError("Subclasses must override pageTitle")
    }

    var actionViewModels: [ActionViewModel] {
        fatalError("Subclasses must override actionViewModels")
    }

    // MARK: - Properties

    lazy var listView: DemoListView = {
        let view = DemoListView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.optionView.accessibilityIdentifier = AccessibilityIdentifiers.SettingsScreen.optionButtonForPaymentType
        return view
    }()

    lazy var shippingAddress = DemoDataSource.shippingAddress

    var paymentStatusPoller: PaymentStatusPoller?

    var session: Session?
    var checkoutSessionId: String?

    override func viewDidLoad() {
        super.viewDidLoad()

        customizeNavigationBackButton()
        setupViews()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        setupCheckoutMode()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        // Stop polling when view disappears to prevent retain cycles
        if isMovingFromParent || isBeingDismissed {
            paymentStatusPoller?.stop()
            paymentStatusPoller = nil
        }
    }

    deinit {
        print("\(type(of: self)):- " + #function)
    }
}

// MARK: - View Setup

extension IntegrationDemoListViewController {

    func setupViews() {
        view.backgroundColor = .awxColor(.backgroundPrimary)
        view.addSubview(listView)

        setupTitle()
        reloadActionButtons()

        let constraints = [
            listView.topAnchor.constraint(equalTo: view.topAnchor),
            listView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            listView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            listView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ]

        NSLayoutConstraint.activate(constraints)
    }

    /// Reloads action buttons in bottomStack based on current actionViewModels.
    /// Subclasses can call this to refresh buttons when actionViewModels changes.
    func reloadActionButtons() {
        // Remove existing buttons
        for view in listView.bottomStack.arrangedSubviews {
            listView.bottomStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }

        // Add buttons based on current actionViewModels
        for action in actionViewModels {
            let button = AWXButton(style: .secondary, title: action.title)
            button.translatesAutoresizingMaskIntoConstraints = false
            button.addTarget(self, action: #selector(onActionButtonTapped(_:)), for: .touchUpInside)
            listView.bottomStack.addArrangedSubview(button)
        }
    }

    func setupTitle() {
        let viewModel = TopViewModel(
            title: pageTitle,
            actionIcon: UIImage(named: "gear")?.withTintColor(.awxColor(.iconLink), renderingMode: .alwaysOriginal),
            actionHandler: { [weak self] in
                self?.onSettingButtonTapped()
            }
        )
        listView.topView.setup(viewModel)
    }

    /// Override in subclasses to customize checkout mode behavior
    @objc func setupCheckoutMode() {
        if ExamplesKeys.useCheckoutSession {
            let mode = ExamplesKeys.checkoutSessionMode
            let caption: String
            switch mode {
            case .setup:
                caption = "Next trigger: \(ExamplesKeys.nextTriggerByType.displayName)"
            case .payment:
                let saveMode = ExamplesKeys.methodSaveMode
                if !saveMode.supportsNextTrigger {
                    caption = "Method save: \(saveMode.rawValue)"
                } else {
                    caption = "Method save: \(saveMode.rawValue) · Next trigger: \(ExamplesKeys.nextTriggerByType.displayName)"
                }
            }
            let viewModel = ConfigActionViewModel(
                configName: "Checkout Session",
                configValue: "Mode: \(mode.rawValue)",
                caption: caption,
                secondaryActionIcon: nil,
                primaryAction: nil
            )
            listView.optionView.setup(viewModel)
        } else {
            let viewModel = ConfigActionViewModel(
                configName: "Payment type",
                configValue: ExamplesKeys.checkoutMode.localizedDescription,
                primaryAction: { [weak self] _ in
                    self?.handleUserTapOptionSelectView()
                }
            )
            listView.optionView.setup(viewModel)
        }
    }

    func onSettingButtonTapped() {
        let optionsViewController = SettingsViewController()
        navigationController?.pushViewController(optionsViewController, animated: true)
    }

    func handleUserTapOptionSelectView() {
        showOptions(CheckoutMode.allCases.map({ $0.localizedDescription }), sender: listView.optionView) { index, _ in
            guard let checkoutMode = CheckoutMode(rawValue: index) else { return }
            ExamplesKeys.checkoutMode = checkoutMode
            self.setupCheckoutMode()
        }
    }

    @objc func onActionButtonTapped(_ sender: UIButton) {
        guard let title = sender.currentTitle,
              let viewModel = actionViewModels.first(where: { $0.title == title }) else {
            return
        }
        viewModel.action()
    }
}

extension IntegrationDemoListViewController {
    private var amount: Decimal {
        ExamplesKeys.checkoutMode == .recurring ? 0 : (Decimal(string: ExamplesKeys.amount) ?? 0)
    }

    func createPaymentSession(force3DS: Bool = ExamplesKeys.force3DS) async throws -> Session {
        let session: Session
        if ExamplesKeys.expressCheckout {
            session = try createUnifiedSessionWithProvider(force3DS: force3DS)
        } else {
            session = try await createUnifiedSessionWithIntent(force3DS: force3DS)
        }
        self.session = session
        self.checkoutSessionId = nil
        return session
    }
    
    func createUnifiedSessionWithIntent(force3DS: Bool = ExamplesKeys.force3DS) async throws -> Session {
        // Create payment intent
        let paymentIntent = try await Airwallex.apiClient.createPaymentIntent(
            amount: amount,
            force3DS: force3DS
        )
        let session = Session(
            paymentIntent: paymentIntent,
            countryCode: ExamplesKeys.countryCode,
            applePayOptions: DemoDataSource.applePayOptions,
            autoCapture: ExamplesKeys.autoCapture,
            billing: shippingAddress,
            lang: ExamplesKeys.sdkLang,
            paymentConsentOptions: consentOptions,
            returnURL: ExamplesKeys.returnUrl
        )
        return session
    }
    
    func createUnifiedSessionWithProvider(force3DS: Bool = ExamplesKeys.force3DS) throws -> Session {
        let amount = self.amount
        let provider = PaymentIntentProvider(
            amount: amount,
            currency: ExamplesKeys.currency,
            customerId: ExamplesKeys.customerId
        ) {
            try await Airwallex.apiClient.createPaymentIntent(
                amount: amount,
                force3DS: force3DS
            )
        }
        let session = Session(
            paymentIntentProvider: provider,
            countryCode: ExamplesKeys.countryCode,
            applePayOptions: DemoDataSource.applePayOptions,
            autoCapture: ExamplesKeys.autoCapture,
            billing: shippingAddress,
            lang: ExamplesKeys.sdkLang,
            paymentConsentOptions: consentOptions,
            returnURL: ExamplesKeys.returnUrl
        )
        return session
    }
    
    private var consentOptions: PaymentConsentOptions? {
        guard ExamplesKeys.checkoutMode != .oneOff else { return nil }
        
        let type = ExamplesKeys.nextTriggerByType
        let reason: MerchantTriggerReason? = (type == .customer) ? nil : .unscheduled
        
        return PaymentConsentOptions(
            nextTriggeredBy: type,
            merchantTriggerReason: reason
        )
    }
    
    func getRequiredBillingContactFields() -> RequiredBillingContactFields {
        var requiredBillingContactFields: RequiredBillingContactFields = []
        if ExamplesKeys.requiresName {
            requiredBillingContactFields.insert(.name)
        }
        if ExamplesKeys.requiresEmail {
            requiredBillingContactFields.insert(.email)
        }
        if ExamplesKeys.requiresPhone {
            requiredBillingContactFields.insert(.phone)
        }
        if ExamplesKeys.requiresAddress {
            requiredBillingContactFields.insert(.address)
        }
        if ExamplesKeys.requiresCountryCode {
            requiredBillingContactFields.insert(.countryCode)
        }
        return requiredBillingContactFields
    }

    func createCheckoutToken(
        paymentMethodTypes: [String]? = nil,
        allowedCardNetworks: [CardBrand]? = nil
    ) async throws -> String {
        let request = try CreateCheckoutSessionRequest.fromExamplesKeys(
            paymentMethodTypes: paymentMethodTypes,
            allowedCardNetworks: allowedCardNetworks
        )
        let checkoutSession = try await Airwallex.apiClient.createCheckoutSession(request: request)
        guard let clientSecret = checkoutSession.clientSecret?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty else {
            throw NSError.airwallexError(localizedMessage: "Missing client_secret in checkout session response.")
        }
        self.session = nil
        self.checkoutSessionId = checkoutSession.id
        return clientSecret
    }

    func checkoutSessionId(from checkoutToken: String) -> String? {
        let segments = checkoutToken.split(separator: ".", omittingEmptySubsequences: false)
        guard segments.count >= 2 else { return nil }
        var base64 = String(segments[1])
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let remainder = base64.count % 4
        if remainder != 0 {
            base64.append(String(repeating: "=", count: 4 - remainder))
        }
        guard let data = Data(base64Encoded: base64),
              let payload = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        if let checkoutId = (payload["checkout_id"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty {
            return checkoutId
        }
        guard let resourceId = payload["resource_id"] as? String else { return nil }
        let candidate = resourceId.split(separator: ":", omittingEmptySubsequences: false).last.map(String.init) ?? resourceId
        return candidate.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
    }

    func promptForCheckoutToken(completion: @escaping (String) -> Void) {
        let alert = UIAlertController(
            title: "Checkout Token",
            message: "Enter checkout token to launch Checkout Session",
            preferredStyle: .alert
        )
        alert.addTextField { textField in
            textField.placeholder = "Checkout token"
            textField.clearButtonMode = .whileEditing
            textField.autocorrectionType = .no
            textField.autocapitalizationType = .none
        }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Continue", style: .default) { [weak self] _ in
            let token = alert.textFields?.first?.text?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !token.isEmpty else {
                self?.showAlert(message: "Checkout token cannot be empty.")
                return
            }
            completion(token)
        })
        present(alert, animated: true)
    }
}

extension IntegrationDemoListViewController: ShippingViewControllerDelegate {
    func shippingViewController(_ controller: ShippingViewController, didEditShipping shipping: ContactInfo) {
        shippingAddress = shipping
        controller.dismiss(animated: true)
    }
}

extension IntegrationDemoListViewController {
    func handlePaymentResult(_ paymentMethod: String?, _ result: PaymentResult) {
        switch result {
        case .success(let consentId):
            if let paymentMethod {
                print("payment method: \(paymentMethod)")
            }
            if let consentId {
                print("payment consent id: \(consentId)")
            }
            showAlert(message: "Your payment has been charged", title: "Payment successful")
        case .inProgress:
            print("Payment in progress, you should check payment status from time to time from backend and show result to the payer")
            if let checkoutSessionId {
                Task {
                    startLoading()
                    await startPollingForCheckoutSession(checkoutSessionId)
                    stopLoading()
                }
            } else if let intentId = session?.paymentIntentId {
                let clientSecret = session?.paymentIntent?.clientSecret
                Task {
                    startLoading()
                    await startPollingForPaymentIntent(intentId, clientSecret: clientSecret)
                    stopLoading()
                }
            } else {
                showAlert(message: "Please wait while we process your payment.", title: "Payment in Progress")
            }
        case .failure(let error):
            showAlert(message: error.localizedDescription, title: "Payment failed")
        case .cancel:
            showAlert(message: "Your payment has been cancelled", title: "Payment cancelled")
        }
        session = nil
        checkoutSessionId = nil
    }
}

// MARK: - Payment Status Polling
extension IntegrationDemoListViewController {
    func startPollingForPaymentIntent(
        _ intentId: String,
        clientSecret: String? = nil,
        onComplete: (() -> Void)? = nil
    ) async {
        await startPolling(
            target: .paymentIntent(
                id: intentId,
                clientSecret: clientSecret ?? session?.paymentIntent?.clientSecret
            ),
            onComplete: onComplete
        )
    }

    func startPollingForCheckoutSession(
        _ sessionId: String,
        onComplete: (() -> Void)? = nil
    ) async {
        await startPolling(
            target: .checkoutSession(id: sessionId),
            onComplete: onComplete
        )
    }

    private func startPolling(
        target: PaymentStatusPoller.Target,
        onComplete: (() -> Void)? = nil
    ) async {
        paymentStatusPoller?.stop()

        let poller = PaymentStatusPoller(
            target: target,
            apiClient: Airwallex.apiClient
        )
        paymentStatusPoller = poller

        do {
            let result = try await poller.poll()
            showAlert(
                message: result.message,
                title: result.id,
                action: onComplete
            )
        } catch let error as PaymentStatusPoller.PollingError {
            switch error {
            case .timeout(let lastStatus):
                showAlert(
                    message: "Payment status \(lastStatus ?? "unknown")",
                    title: "Polling timeout",
                    action: onComplete
                )
            case .apiError(let underlyingError):
                showAlert(
                    message: "Error checking payment status: \(underlyingError.localizedDescription)",
                    title: "Error",
                    action: onComplete
                )
            }
        } catch {
            showAlert(
                message: "Error checking payment status: \(error.localizedDescription)",
                title: "Error",
                action: onComplete
            )
        }
    }
}
