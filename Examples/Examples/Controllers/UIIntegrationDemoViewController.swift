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
        [
            ActionViewModel(
                title: "Launch default payments list",
                action: { [weak self] in
                    self?.launchDefaultPaymentsList(launchStyle: .push)
                }
            ),
            ActionViewModel(
                title: "Launch default payments list (dialog)",
                action: { [weak self] in
                    self?.launchDefaultPaymentsList(launchStyle: .present)
                }
            ),
            ActionViewModel(
                title: "Launch custom payments list",
                action: { [weak self] in
                    self?.launchCustomPaymentsList()
                }
            ),
            ActionViewModel(
                title: "Launch card payment",
                action: { [weak self] in
                    self?.launchCardPayment(launchStyle: .push)
                }
            ),
            ActionViewModel(
                title: "Launch card payment (dialog)",
                action: { [weak self] in
                    self?.launchCardPayment(launchStyle: .present)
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
    }
}

// MARK: - UI Integration Actions

private extension UIIntegrationDemoViewController {

    func launchDefaultPaymentsList(launchStyle: PaymentSheet.LaunchStyle) {
        Task {
            startLoading()
            do {
                let session = try await createPaymentSession()
                ExamplesKeys.configureSDKEnvironment()
                let configuration = PaymentSheet.Configuration()
                configuration.layout = ExamplesKeys.paymentLayout
                let sheet = PaymentSheet(
                    context: try PaymentContext(session: session, hostViewController: self),
                    configuration: configuration
                ) { [weak self] paymentMethod, result in
                    self?.handlePaymentResult(paymentMethod, result)
                }
                try sheet.launch(style: launchStyle)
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
                ExamplesKeys.configureSDKEnvironment()
                let configuration = PaymentSheet.Configuration()
                configuration.layout = ExamplesKeys.paymentLayout
                let sheet = PaymentSheet(
                    context: try PaymentContext(session: session, hostViewController: self),
                    configuration: configuration
                ) { [weak self] paymentMethod, result in
                    self?.handlePaymentResult(paymentMethod, result)
                }
                try sheet.launch(style: .push)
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
                ExamplesKeys.configureSDKEnvironment()
                let configuration = PaymentSheet.Configuration()
                configuration.elementType = .addCard
                configuration.supportedCardBrands = AWXCardBrand.allAvailable
                let sheet = PaymentSheet(
                    context: try PaymentContext(session: session, hostViewController: self),
                    configuration: configuration
                ) { [weak self] paymentMethod, result in
                    self?.handlePaymentResult(paymentMethod, result)
                }
                try sheet.launch(style: launchStyle)
            } catch {
                showAlert(message: error.localizedDescription)
            }
            stopLoading()
        }
    }

    func launchShippingAddressDialog() {
        let controller = AWXShippingViewController(
            shipping: shippingAddress,
            delegate: self
        )
        let nav = UINavigationController(rootViewController: controller)
        navigationController?.present(nav, animated: true)
    }

    func launchEmbeddedElement(elementType: PaymentSheet.ElementType,
                               showsApplePayAsPrimaryButton: Bool) {
        let controller = EmbeddedIntegrationDemoViewController(
            elementType: elementType,
            showsApplePayAsPrimaryButton: showsApplePayAsPrimaryButton
        )
        navigationController?.pushViewController(controller, animated: true)
    }
}
