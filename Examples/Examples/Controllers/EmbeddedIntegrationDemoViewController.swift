//
//  EmbeddedIntegrationDemoViewController.swift
//  Examples
//
//  Created by Weiping Li on 2025/1/21.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import Airwallex
import UIKit

class EmbeddedIntegrationDemoViewController: IntegrationDemoListViewController {

    // MARK: - Properties

    private var paymentElement: PaymentElement?
    private lazy var keyboardHandler = KeyboardHandler()

    private lazy var loadingIndicator: UIActivityIndicatorView = {
        let indicator = UIActivityIndicatorView(style: .large)
        indicator.translatesAutoresizingMaskIntoConstraints = false
        indicator.hidesWhenStopped = true
        return indicator
    }()

    let showsApplePayAsPrimaryButton: Bool
    let elementType: PaymentSheet.ElementType
    let checkoutToken: String?

    init(
        elementType: PaymentSheet.ElementType,
        showsApplePayAsPrimaryButton: Bool,
        checkoutToken: String? = nil
    ) {
        self.elementType = elementType
        self.showsApplePayAsPrimaryButton = showsApplePayAsPrimaryButton
        self.checkoutToken = checkoutToken
        super.init(nibName: nil, bundle: nil)
    }

    @MainActor required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Abstract Property Overrides

    override var pageTitle: String {
        "Demo Store"
    }

    override var actionViewModels: [ActionViewModel] {
        []
    }

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        setupShoppingCartUI()
        loadPaymentElement()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        keyboardHandler.startObserving(listView.scrollView)
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        keyboardHandler.stopObserving()
    }
}

// MARK: - UI Setup

private extension EmbeddedIntegrationDemoViewController {

    func setupShoppingCartUI() {
        // Navigation title
        navigationItem.title = "Demo checkout"
        navigationItem.largeTitleDisplayMode = .never

        // Hide optionView, gear button, and page title
        listView.optionView.isHidden = true
        listView.topView.isHidden = true
        listView.bottomStack.isHidden = true
        listView.separator.isHidden = true

        // Add order info to top stack (hidden in Checkout Session SETUP mode)
        let shouldHideOrderInfo = ExamplesKeys.useCheckoutSession && ExamplesKeys.checkoutSessionMode == .setup
        if !shouldHideOrderInfo {
            let orderInfoView = OrderInfoView(
                order: DemoDataSource.createOrder(),
                amount: Decimal(string: ExamplesKeys.amount) ?? 0,
                currency: ExamplesKeys.currency,
                countryCode: ExamplesKeys.countryCode
            )
            orderInfoView.translatesAutoresizingMaskIntoConstraints = false
            listView.topStack.addArrangedSubview(orderInfoView)
            listView.topStack.setCustomSpacing(40, after: orderInfoView)
        }

        //  Custom loading indicator
        view.addSubview(loadingIndicator)
        NSLayoutConstraint.activate([
            loadingIndicator.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            loadingIndicator.centerYAnchor.constraint(equalTo: view.centerYAnchor),
        ])
    }
}

// MARK: - Payment Element

private extension EmbeddedIntegrationDemoViewController {

    func loadPaymentElement() {
        Task {
            loadingIndicator.startAnimating()
            do {
                let element: PaymentElement
                if ExamplesKeys.useCheckoutSession {
                    element = try await createCheckoutSessionElement()
                } else {
                    element = try await createPaymentIntentElement()
                }
                self.paymentElement = element

                let paymentMethodsLabel = UILabel()
                paymentMethodsLabel.text = "Payment methods"
                paymentMethodsLabel.font = .awxFont(.title3, weight: .bold)
                paymentMethodsLabel.textColor = .awxColor(.textPrimary)
                listView.topStack.addArrangedSubview(paymentMethodsLabel)
                listView.topStack.setCustomSpacing(24, after: paymentMethodsLabel)

                let elementView = element.view
                elementView.translatesAutoresizingMaskIntoConstraints = false
                listView.topStack.addArrangedSubview(elementView)
            } catch {
                showAlert(message: error.localizedDescription)
            }
            loadingIndicator.stopAnimating()
        }
    }

    func createPaymentIntentElement() async throws -> PaymentElement {
        let session = try await createPaymentSession()
        var configuration = PaymentSheet.Configuration()
        configuration.requiredBillingContactFields = getRequiredBillingContactFields()
        configuration.layout = ExamplesKeys.paymentLayout
        configuration.applePayButton.showsAsPrimaryButton = showsApplePayAsPrimaryButton
        configuration.elementType = elementType
        return try await PaymentElement(
            session: session,
            configuration: configuration,
            delegate: self
        )
    }

    func createCheckoutSessionElement() async throws -> PaymentElement {
        let token: String
        if let checkoutToken {
            token = checkoutToken
            self.checkoutSessionId = checkoutSessionId(from: checkoutToken)
        } else if elementType == .addCard {
            token = try await createCheckoutToken(
                paymentMethodTypes: [PaymentMethodKeys.card],
                allowedCardNetworks: CardBrand.allAvailable
            )
        } else {
            token = try await createCheckoutToken()
        }

        var configuration = PaymentSheet.CheckoutConfiguration()
        configuration.applePayOptions = DemoDataSource.applePayOptions
        configuration.applePayButton.showsAsPrimaryButton = showsApplePayAsPrimaryButton
        configuration.hidePaymentConsents = (elementType == .addCard)
        return try await PaymentElement(
            checkoutToken: token,
            configuration: configuration,
            delegate: self
        )
    }
}

// MARK: - PaymentElementDelegate

extension EmbeddedIntegrationDemoViewController: PaymentElementDelegate {

    func paymentElement(
        _ element: PaymentElement,
        onProcessingStateChangedFor paymentMethod: String?,
        isProcessing: Bool
    ) -> Bool {
        if isProcessing {
            print("Payment started for method: \(paymentMethod ?? "")")
            loadingIndicator.startAnimating()
            view.isUserInteractionEnabled = false
        } else {
            loadingIndicator.stopAnimating()
            view.isUserInteractionEnabled = true
        }
        return true
    }

    func paymentElement(
        _ element: PaymentElement,
        didCompleteWith paymentMethod: String?,
        result: PaymentResult
    ) {
        let action: () -> Void = { [weak self] in
            self?.navigationController?.popViewController(animated: true)
        }
        switch result {
        case .success(let consentId):
            if let paymentMethod {
                print("Payment method: \(paymentMethod)")
            }
            if let consentId {
                print("Payment consent created with ID: \(consentId)")
            }
            showAlert(
                message: "Your payment has been charged",
                title: "Payment successful",
                action: action
            )
        case .inProgress:
            if let checkoutSessionId {
                Task { [weak self] in
                    guard let self else { return }
                    startLoading()
                    await startPollingForCheckoutSession(checkoutSessionId, onComplete: action)
                    stopLoading()
                }
            } else if let intentId = session?.paymentIntentId {
                let clientSecret = session?.paymentIntent?.clientSecret
                Task { [weak self] in
                    guard let self else { return }
                    startLoading()
                    await startPollingForPaymentIntent(intentId, clientSecret: clientSecret, onComplete: action)
                    stopLoading()
                }
            } else {
                showAlert(
                    message: "Please wait while we process your payment.",
                    title: "Payment in Progress",
                    action: action
                )
            }
        case .failure(let error):
            showAlert(
                message: error.localizedDescription,
                title: "Payment failed",
                action: action
            )
        case .cancel:
            showAlert(
                message: "Your payment has been cancelled",
                title: "Payment cancelled"
            )
        }
    }

    func paymentElement(
        _ element: PaymentElement,
        validationFailedFor paymentMethod: String?,
        invalidInputView: UIView
    ) {
        let rect = invalidInputView.convert(invalidInputView.bounds, to: listView.scrollView)
        listView.scrollView.scrollRectToVisible(rect, animated: true)
    }
}
