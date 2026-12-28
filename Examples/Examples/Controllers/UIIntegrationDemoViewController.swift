//
//  UIIntegrationDemoViewController.swift
//  Examples
//
//  Created by Weiping Li on 2025/1/21.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import Airwallex
import UIKit

class UIIntegrationDemoViewController: IntegrationDemoListViewController {

    // MARK: - Abstract Property Overrides

    override var pageTitle: String {
        "Integrate with Airwallex UI"
    }

    override var actionViewModels: [ActionViewModel] {
        let isCheckoutSession = ExamplesKeys.useCheckoutSession
        var viewModels = [
            ActionViewModel(
                title: "Launch default payments list",
                action: { [weak self] in
                    if isCheckoutSession {
                        self?.launchCheckoutSessionDefaultPaymentsList(launchStyle: .push)
                    } else {
                        self?.launchDefaultPaymentsList(launchStyle: .push)
                    }
                }
            ),
            ActionViewModel(
                title: "Launch default payments list (dialog)",
                action: { [weak self] in
                    if isCheckoutSession {
                        self?.launchCheckoutSessionDefaultPaymentsList(launchStyle: .present)
                    } else {
                        self?.launchDefaultPaymentsList(launchStyle: .present)
                    }
                }
            ),
            ActionViewModel(
                title: "Launch custom payments list",
                action: { [weak self] in
                    if isCheckoutSession {
                        self?.launchCheckoutSessionCustomPaymentsList()
                    } else {
                        self?.launchCustomPaymentsList()
                    }
                }
            ),
            ActionViewModel(
                title: "Launch card payment",
                action: { [weak self] in
                    if isCheckoutSession {
                        self?.launchCheckoutSessionCardPayment(launchStyle: .push)
                    } else {
                        self?.launchCardPayment(launchStyle: .push)
                    }
                }
            ),
            ActionViewModel(
                title: "Launch card payment (dialog)",
                action: { [weak self] in
                    if isCheckoutSession {
                        self?.launchCheckoutSessionCardPayment(launchStyle: .present)
                    } else {
                        self?.launchCardPayment(launchStyle: .present)
                    }
                }
            ),
            ActionViewModel(
                title: "Embedded element",
                action: { [weak self] in
                    self?.launchEmbeddedElement(
                        elementType: .paymentSheet,
                        showsApplePayAsPrimaryButton: true
                    )
                }
            ),
            ActionViewModel(
                title: "Embedded element (inline Apple Pay)",
                action: { [weak self] in
                    self?.launchEmbeddedElement(
                        elementType: .paymentSheet,
                        showsApplePayAsPrimaryButton: false
                    )
                }
            ),
            ActionViewModel(
                title: "Embedded element (card only)",
                action: { [weak self] in
                    self?.launchEmbeddedElement(
                        elementType: .addCard,
                        showsApplePayAsPrimaryButton: true
                    )
                }
            ),
            ActionViewModel(
                title: "Launch shipping address (dialog)",
                action: { [weak self] in
                    self?.launchShippingAddressDialog()
                }
            ),
        ]
        if isCheckoutSession {
            viewModels.append(
                ActionViewModel(
                    title: "Launch with manual token",
                    action: { [weak self] in
                        self?.launchCheckoutSessionWithManualToken()
                    }
                )
            )
        }
        return viewModels
    }

    override func setupCheckoutMode() {
        super.setupCheckoutMode()
        reloadActionButtons()
    }
}

// MARK: - Payment Intent Integration

private extension UIIntegrationDemoViewController {

    func launchDefaultPaymentsList(launchStyle: PaymentSheet.LaunchStyle) {
        Task {
            startLoading()
            do {
                let session = try await createPaymentSession()
                var configuration = PaymentSheet.Configuration()
                configuration.layout = ExamplesKeys.paymentLayout
                configuration.requiredBillingContactFields = getRequiredBillingContactFields()
                let sheet = PaymentSheet(
                    session: session,
                    configuration: configuration
                ) { [weak self = self] paymentMethod, result in
                    self?.handlePaymentResult(paymentMethod, result)
                }
                try sheet.launch(from: self, style: launchStyle)
            } catch {
                showAlert(message: error.localizedDescription)
            }
            stopLoading()
        }
    }

    func launchCustomPaymentsList() {
        Task {
            startLoading()
            do {
                let session = try await createPaymentSession()
                var configuration = PaymentSheet.Configuration()
                configuration.layout = ExamplesKeys.paymentLayout
                configuration.paymentMethods = [PaymentMethodKeys.applePay, PaymentMethodKeys.card]
                configuration.requiredBillingContactFields = getRequiredBillingContactFields()
                let sheet = PaymentSheet(
                    session: session,
                    configuration: configuration
                ) { [weak self = self] paymentMethod, result in
                    self?.handlePaymentResult(paymentMethod, result)
                }
                try sheet.launch(from: self, style: .push)
            } catch {
                showAlert(message: error.localizedDescription)
            }
            stopLoading()
        }
    }

    func launchCardPayment(launchStyle: PaymentSheet.LaunchStyle) {
        Task {
            startLoading()
            do {
                let session = try await createPaymentSession()
                var configuration = PaymentSheet.Configuration()
                configuration.elementType = .addCard
                configuration.supportedCardBrands = CardBrand.allAvailable
                configuration.requiredBillingContactFields = getRequiredBillingContactFields()
                let sheet = PaymentSheet(
                    session: session,
                    configuration: configuration
                ) { [weak self = self] paymentMethod, result in
                    self?.handlePaymentResult(paymentMethod, result)
                }
                try sheet.launch(from: self, style: launchStyle)
            } catch {
                showAlert(message: error.localizedDescription)
            }
            stopLoading()
        }
    }
}

// MARK: - Checkout Session Integration

private extension UIIntegrationDemoViewController {

    func launchCheckoutSessionDefaultPaymentsList(launchStyle: PaymentSheet.LaunchStyle) {
        Task {
            startLoading()
            do {
                let checkoutToken = try await createCheckoutToken()
                var configuration = PaymentSheet.CheckoutConfiguration()
                configuration.applePayOptions = DemoDataSource.applePayOptions
                let sheet = PaymentSheet(
                    checkoutToken: checkoutToken,
                    configuration: configuration
                ) { [weak self = self] paymentMethod, result in
                    self?.handlePaymentResult(paymentMethod, result)
                }
                try sheet.launch(from: self, style: launchStyle)
            } catch {
                showAlert(message: error.localizedDescription)
            }
            stopLoading()
        }
    }

    func launchCheckoutSessionCustomPaymentsList() {
        Task {
            startLoading()
            do {
                let checkoutToken = try await createCheckoutToken(
                    paymentMethodTypes: [PaymentMethodKeys.applePay, PaymentMethodKeys.card]
                )
                var configuration = PaymentSheet.CheckoutConfiguration()
                configuration.applePayOptions = DemoDataSource.applePayOptions
                let sheet = PaymentSheet(
                    checkoutToken: checkoutToken,
                    configuration: configuration
                ) { [weak self = self] paymentMethod, result in
                    self?.handlePaymentResult(paymentMethod, result)
                }
                try sheet.launch(from: self, style: .push)
            } catch {
                showAlert(message: error.localizedDescription)
            }
            stopLoading()
        }
    }

    func launchCheckoutSessionCardPayment(launchStyle: PaymentSheet.LaunchStyle) {
        Task {
            startLoading()
            do {
                let checkoutToken = try await createCheckoutToken(
                    paymentMethodTypes: [PaymentMethodKeys.card],
                    allowedCardNetworks: CardBrand.allAvailable
                )
                var configuration = PaymentSheet.CheckoutConfiguration()
                configuration.applePayOptions = DemoDataSource.applePayOptions
                configuration.hidePaymentConsents = true
                let sheet = PaymentSheet(
                    checkoutToken: checkoutToken,
                    configuration: configuration
                ) { [weak self = self] paymentMethod, result in
                    self?.handlePaymentResult(paymentMethod, result)
                }
                try sheet.launch(from: self, style: launchStyle)
            } catch {
                showAlert(message: error.localizedDescription)
            }
            stopLoading()
        }
    }

    func launchCheckoutSessionWithManualToken() {
        promptForCheckoutToken { [weak self] checkoutToken in
            guard let self else { return }
            let options = [
                "PaymentSheet (push)",
                "PaymentSheet (dialog)",
                "Embedded element",
                "Embedded element (inline Apple Pay)",
            ]
            self.showOptions(options, sender: nil) { index, _ in
                switch index {
                case 0:
                    self.launchCheckoutSessionSheet(checkoutToken: checkoutToken, launchStyle: .push)
                case 1:
                    self.launchCheckoutSessionSheet(checkoutToken: checkoutToken, launchStyle: .present)
                case 2:
                    self.launchEmbeddedElement(
                        elementType: .paymentSheet,
                        showsApplePayAsPrimaryButton: true,
                        checkoutToken: checkoutToken
                    )
                case 3:
                    self.launchEmbeddedElement(
                        elementType: .paymentSheet,
                        showsApplePayAsPrimaryButton: false,
                        checkoutToken: checkoutToken
                    )
                default:
                    break
                }
            }
        }
    }

    func launchCheckoutSessionSheet(
        checkoutToken: String,
        launchStyle: PaymentSheet.LaunchStyle
    ) {
        do {
            self.session = nil
            self.checkoutSessionId = checkoutSessionId(from: checkoutToken)
            var configuration = PaymentSheet.CheckoutConfiguration()
            configuration.applePayOptions = DemoDataSource.applePayOptions
            let sheet = PaymentSheet(
                checkoutToken: checkoutToken,
                configuration: configuration
            ) { [weak self] paymentMethod, result in
                self?.handlePaymentResult(paymentMethod, result)
            }
            try sheet.launch(from: self, style: launchStyle)
        } catch {
            showAlert(message: error.localizedDescription)
        }
    }
}

// MARK: - Shared Actions

private extension UIIntegrationDemoViewController {

    func launchEmbeddedElement(
        elementType: PaymentSheet.ElementType,
        showsApplePayAsPrimaryButton: Bool,
        checkoutToken: String? = nil
    ) {
        let controller = EmbeddedIntegrationDemoViewController(
            elementType: elementType,
            showsApplePayAsPrimaryButton: showsApplePayAsPrimaryButton,
            checkoutToken: checkoutToken
        )
        navigationController?.pushViewController(controller, animated: true)
    }

    func launchShippingAddressDialog() {
        let controller = ShippingViewController(
            shipping: shippingAddress,
            delegate: self
        )
        let nav = UINavigationController(rootViewController: controller)
        navigationController?.present(nav, animated: true)
    }
}
