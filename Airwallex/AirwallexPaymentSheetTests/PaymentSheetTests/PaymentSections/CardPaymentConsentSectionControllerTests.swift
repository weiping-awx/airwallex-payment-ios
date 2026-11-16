//
//  CardPaymentConsentSectionControllerTests.swift
//  AirwallexPaymentSheetTests
//
//  Created by Weiping Li on 2025/4/14.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
import AirwallexCoreSwift
@testable import AirwallexPaymentSheet
import UIKit
import XCTest

class CardPaymentConsentSectionControllerTests: BasePaymentSectionControllerTests {
    
    private var firstConsentId: String {
        mockMethodProvider.consents.first?.id ?? ""
    }
    
    override func setUp() {
        super.setUp()
        let methodType = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [methodType]
        mockMethodProvider.selectedMethod = methodType
        
        guard let data = Bundle.dataOfFile("payment_consents") else {
            XCTFail()
            return
        }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        guard let response = try? decoder.decode(PagedResponse<PaymentConsent>.self, from: data),
              response.items.count == 2 else {
            XCTFail()
            return
        }
        mockMethodProvider.consents = response.items
        mockSectionProvider.preferConsentPayment = true
    }
    
    func testInitWithSingleConsent() {
        mockMethodProvider.consents.removeLast()
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()
        guard let anySectionController = mockManager.sectionControllers[PaymentSectionType.cardPaymentConsent],
              let sectionController = anySectionController.embededSectionController as? CardPaymentConsentSectionController else {
            XCTFail()
            return
        }
        XCTAssertEqual(mockManager.sections, [.methodList, .cardPaymentConsent])
        XCTAssertEqual(sectionController.section, PaymentSectionType.cardPaymentConsent)
        XCTAssert(sectionController.items.contains(.selectedConsent))
        XCTAssertEqual(sectionController.mode, CardPaymentConsentSectionController.Mode.consentPayment)
    }
    
    func testInitWithMultipleConsent() {
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()
        guard let anySectionController = mockManager.sectionControllers[PaymentSectionType.cardPaymentConsent],
              let sectionController = anySectionController.embededSectionController as? CardPaymentConsentSectionController else {
            XCTFail()
            return
        }
        XCTAssertEqual(mockManager.sections, [.methodList, .cardPaymentConsent])
        XCTAssertEqual(sectionController.section, PaymentSectionType.cardPaymentConsent)
        XCTAssert(sectionController.items.contains(firstConsentId))
        XCTAssert(sectionController.items.contains(mockMethodProvider.consents.last?.id ?? ""))
        XCTAssertEqual(sectionController.mode, CardPaymentConsentSectionController.Mode.consentList)
    }
    
    func testInitWithAccordionLayout() {
        mockSectionProvider.layout = .accordion
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()
        guard let anySectionController = mockManager.sectionControllers[PaymentSectionType.cardPaymentConsent],
              let sectionController = anySectionController.embededSectionController as? CardPaymentConsentSectionController else {
            XCTFail()
            return
        }
        XCTAssertEqual(mockManager.sections, [.cardPaymentConsent])
        XCTAssertEqual(sectionController.section, PaymentSectionType.cardPaymentConsent)
        XCTAssert(sectionController.items.contains(.accordionKey))
        
        sectionController.collectionView(didSelectItem: sectionController.sectionItem(firstConsentId), at: IndexPath())
        mockViewController.view.layoutIfNeeded()
        XCTAssertEqual(sectionController.mode, .consentPayment)
        XCTAssert(sectionController.items.contains(.accordionKey))
    }
    
    func testToggleListAndPaymentMode() {
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()
        guard let anySectionController = mockManager.sectionControllers[PaymentSectionType.cardPaymentConsent],
              let sectionController = anySectionController.embededSectionController as? CardPaymentConsentSectionController else {
            XCTFail()
            return
        }
        XCTAssertEqual(sectionController.mode, CardPaymentConsentSectionController.Mode.consentList)
        
        let firstConsentSectionItem = sectionController.sectionItem(firstConsentId)
        guard let indexPath = mockManager.diffableDataSource.indexPath(for: firstConsentSectionItem) else {
            XCTFail()
            return
        }
        sectionController.collectionView(didSelectItem: firstConsentSectionItem, at: indexPath)
        mockViewController.view.layoutIfNeeded()
        XCTAssertEqual(sectionController.mode, CardPaymentConsentSectionController.Mode.consentPayment)
        
        guard let cell = sectionController.context.cellForItem(sectionController.sectionItem(.selectedConsent)) as? CardSelectedConsentCell else {
            XCTFail()
            return
        }
        cell.viewModel?.buttonAction()
        XCTAssertEqual(sectionController.mode, CardPaymentConsentSectionController.Mode.consentList)
        mockViewController.view.layoutIfNeeded()
        guard let cell = sectionController.context.cellForItem(sectionController.sectionItem(.addNewCardToggle)) as? CardPaymentToggleCell  else {
            XCTFail()
            return
        }
        mockSectionProvider.actionCalled = false
        cell.viewModel?.buttonAction()
        XCTAssertTrue(mockSectionProvider.actionCalled)
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()
        XCTAssertEqual(mockManager.sections, [.methodList, .cardPaymentNew])
        XCTAssertFalse(mockSectionProvider.preferConsentPayment)
    }
    
    func testCheckoutValidation() {
        mockMethodProvider.consents.removeLast()
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()
        guard let anySectionController = mockManager.sectionControllers[PaymentSectionType.cardPaymentConsent],
              let sectionController = anySectionController.embededSectionController as? CardPaymentConsentSectionController else {
                  XCTFail()
                  return
              }
        
        // test checkout with invalid CVC shows inline error
        guard let cell = sectionController.context.cellForItem(sectionController.sectionItem(.checkoutButton)) as? CheckoutButtonCell else {
            XCTFail()
            return
        }

        // Get CVC field and verify inline error is shown on validation failure
        guard let cvcCell = sectionController.context.cellForItem(sectionController.sectionItem(.cvcField)) as? InfoCollectorCell else {
            XCTFail()
            return
        }
        cvcCell.viewModel?.text = nil
        cell.viewModel?.checkoutAction()
        // Validation failures now show inline errors instead of alerts
        XCTAssertNotNil(cvcCell.viewModel?.errorHint)
    }

    // MARK: - Checkout Tests

    func testCheckout_ValidCVC_CallsConfirmConsentPayment() async {
        let mockProviders = mockSectionProvider.configureMockCheckoutProviders()
        mockMethodProvider.consents.removeLast()
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()

        guard let anySectionController = mockManager.sectionControllers[PaymentSectionType.cardPaymentConsent],
              let sectionController = anySectionController.embededSectionController as? CardPaymentConsentSectionController else {
            XCTFail()
            return
        }

        guard let cvcCell = sectionController.context.cellForItem(sectionController.sectionItem(.cvcField)) as? InfoCollectorCell else {
            XCTFail()
            return
        }
        cvcCell.viewModel?.text = "123"

        guard let checkoutCell = sectionController.context.cellForItem(sectionController.sectionItem(.checkoutButton)) as? CheckoutButtonCell else {
            XCTFail()
            return
        }

        checkoutCell.viewModel?.checkoutAction()
        await waitUntilTrue { mockProviders.confirmConsentPaymentCalled }

        XCTAssertTrue(mockProviders.confirmConsentPaymentCalled)
        XCTAssertEqual(mockProviders.confirmConsentPaymentConsent?.paymentMethod?.card?.cvc, "123")
    }

    func testCheckout_ValidCVC_ForwardsResultToDelegate() async {
        let mockProviders = mockSectionProvider.configureMockCheckoutProviders()
        let error = NSError(domain: "CardPaymentConsentSectionControllerTests", code: -1, userInfo: [NSLocalizedDescriptionKey: "consent failed"])
        mockProviders.consentPaymentResult = .failure(error)
        let resultDelegate = MockPaymentResultDelegate()
        mockSectionProvider.paymentUIContext.onPaymentResult = { _, result in resultDelegate.record(result) }
        mockMethodProvider.consents.removeLast()
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()

        guard let anySectionController = mockManager.sectionControllers[PaymentSectionType.cardPaymentConsent],
              let sectionController = anySectionController.embededSectionController as? CardPaymentConsentSectionController else {
            XCTFail()
            return
        }
        guard let cvcCell = sectionController.context.cellForItem(sectionController.sectionItem(.cvcField)) as? InfoCollectorCell else {
            XCTFail()
            return
        }
        cvcCell.viewModel?.text = "123"
        guard let checkoutCell = sectionController.context.cellForItem(sectionController.sectionItem(.checkoutButton)) as? CheckoutButtonCell else {
            XCTFail()
            return
        }
        checkoutCell.viewModel?.checkoutAction()
        await waitUntilTrue { resultDelegate.result?.isFailure == true }

        XCTAssertTrue(resultDelegate.result?.isFailure == true)
        XCTAssertEqual(resultDelegate.error?.localizedDescription, "consent failed")
    }

    func testConsentViewModelResolvesMaestroFromMastercardBin() {
        let maestroConsent = PaymentConsent(
            id: "cst_maestro",
            paymentMethod: PaymentMethod(
                type: PaymentMethodKeys.card,
                id: "mtd_maestro",
                card: Card(bin: "560000", last4: "1234", brand: "mastercard", numberType: .pan)
            ),
            status: .verified,
            nextTriggeredBy: .customer
        )
        mockMethodProvider.consents = [maestroConsent]
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()

        guard let anySectionController = mockManager.sectionControllers[.cardPaymentConsent],
              let sectionController = anySectionController.embededSectionController as? CardPaymentConsentSectionController,
              let cell = sectionController.context.cellForItem(sectionController.sectionItem(.selectedConsent)) as? CardSelectedConsentCell else {
            XCTFail()
            return
        }

        XCTAssertEqual(maestroConsent.paymentMethod?.card?.brand, "mastercard")
        XCTAssertEqual(cell.viewModel?.text, "Maestro •••• 1234")
        XCTAssertEqual(cell.viewModel?.image?.pngData(), UIImage.image(for: .maestro)?.pngData())
    }

    func testConsentViewModelPreservesServerBrandDisplayName() {
        let unionPayConsent = PaymentConsent(
            id: "cst_unionpay",
            paymentMethod: PaymentMethod(
                type: PaymentMethodKeys.card,
                id: "mtd_unionpay",
                card: Card(bin: "620000", last4: "0005", brand: "union pay", numberType: .pan)
            ),
            status: .verified,
            nextTriggeredBy: .customer
        )
        mockMethodProvider.consents = [unionPayConsent]
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()

        guard let anySectionController = mockManager.sectionControllers[.cardPaymentConsent],
              let sectionController = anySectionController.embededSectionController as? CardPaymentConsentSectionController,
              let cell = sectionController.context.cellForItem(sectionController.sectionItem(.selectedConsent)) as? CardSelectedConsentCell else {
            XCTFail()
            return
        }
        XCTAssertEqual(cell.viewModel?.text, "Union Pay •••• 0005")
        XCTAssertEqual(cell.viewModel?.image?.pngData(), UIImage.image(for: .unionPay)?.pngData())
    }

    private func waitUntilTrue(
        timeout: TimeInterval = 1,
        _ condition: @escaping () -> Bool
    ) async {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition(), Date() < deadline {
            await Task.yield()
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
    }
}

// MARK: - Item Identifiers (mirroring CardPaymentConsentSectionController)
private extension String {
    static let accordionKey = "accordionKey"
    static let addNewCardToggle = "addNewCardToggle"
    static let checkoutButton = "checkoutButton"
    static let cvcField = "cvcField"
    static let selectedConsent = "selectedConsent"
}
