//
//  PaymentSheetUIContextTests.swift
//  AirwallexPaymentSheetTests
//
//  Created by Weiping Li on 2026/3/9.
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexPayment
@testable import AirwallexPaymentSheet
import PassKit
import UIKit
import XCTest

@MainActor
class PaymentSheetUIContextTests: XCTestCase {

    var sut: PaymentSheetUIContext!

    override func setUp() {
        super.setUp()
        sut = PaymentSheetUIContext()
    }

    override func tearDown() {
        sut = nil
        super.tearDown()
    }

    // MARK: - Initialization

    func testInit_DefaultValues() {
        XCTAssertNil(sut.viewController)
        XCTAssertNil(sut.onPaymentResult)
        XCTAssertNil(sut.dismissAction)
        XCTAssertEqual(sut.layout, .tab)
        XCTAssertTrue(sut.showsApplePayAsPrimaryButton)
        XCTAssertNil(sut.paymentElement)
        XCTAssertFalse(sut.isEmbedded)
    }

    func testInit_WithResultHandler() {
        var called = false
        sut = PaymentSheetUIContext { _, _ in
            called = true
        }
        sut.onPaymentResult?(nil, .cancel)
        XCTAssertTrue(called)
    }

    // MARK: - Properties

    func testViewControllerIsWeak() {
        var vc: UIViewController? = UIViewController()
        sut.viewController = vc
        XCTAssertNotNil(sut.viewController)
        vc = nil
        XCTAssertNil(sut.viewController)
    }

    func testPaymentElementIsWeak() async throws {
        let methodProvider = MockMethodProvider(methods: [], consents: [])
        var element: PaymentElement? = try await PaymentElement(
            methodProvider: methodProvider,
            delegate: MockPaymentResultDelegate()
        )
        sut.paymentElement = element
        XCTAssertNotNil(sut.paymentElement)
        XCTAssertTrue(sut.isEmbedded)
        element = nil
        XCTAssertNil(sut.paymentElement)
        XCTAssertFalse(sut.isEmbedded)
    }

    func testIsEmbedded_ReturnsTrueWhenPaymentElementSet() async throws {
        let methodProvider = MockMethodProvider(methods: [], consents: [])
        let element = try await PaymentElement(
            methodProvider: methodProvider,
            delegate: MockPaymentResultDelegate()
        )
        sut.paymentElement = element
        XCTAssertTrue(sut.isEmbedded)
        _ = element // keep alive
    }

    func testIsEmbedded_ReturnsFalseWhenPaymentElementNil() {
        XCTAssertFalse(sut.isEmbedded)
    }

    func testLayout_CanBeChanged() {
        XCTAssertEqual(sut.layout, .tab)
        sut.layout = .accordion
        XCTAssertEqual(sut.layout, .accordion)
    }

    func testShowsApplePayAsPrimaryButton_CanBeChanged() {
        XCTAssertTrue(sut.showsApplePayAsPrimaryButton)
        sut.applePayButtonConfiguration.showsAsPrimaryButton = false
        XCTAssertFalse(sut.showsApplePayAsPrimaryButton)
    }

    func testApplePayButtonConfiguration_DefaultButtonType_IsNil() {
        XCTAssertNil(sut.applePayButtonConfiguration.buttonType)
    }

    func testApplePayButtonConfiguration_CanSetButtonType() {
        sut.applePayButtonConfiguration.buttonType = .checkout
        XCTAssertEqual(sut.applePayButtonConfiguration.buttonType, .checkout)
    }

    func testCheckoutButtonConfiguration_DefaultTitle_IsNil() {
        XCTAssertNil(sut.checkoutButtonConfiguration.title)
    }

    func testCheckoutButtonConfiguration_CanSetCustomTitle() {
        sut.checkoutButtonConfiguration.title = "Subscribe"
        XCTAssertEqual(sut.checkoutButtonConfiguration.title, "Subscribe")
    }

    func testImageLoader_IsLazilyCreated() {
        let loader1 = sut.imageLoader
        let loader2 = sut.imageLoader
        XCTAssertTrue(loader1 === loader2)
    }

    func testLocalizedString_UsesSelectedLanguagePerContext() {
        let japaneseContext = PaymentSheetUIContext(language: .japanese)
        let germanContext = PaymentSheetUIContext(language: .german)

        XCTAssertEqual(
            NSLocalizedString(
                "Pay",
                bundle: .paymentSheet.language(japaneseContext.language),
                comment: ""
            ),
            "支払う"
        )
        XCTAssertEqual(
            NSLocalizedString(
                "Pay",
                bundle: .paymentSheet.language(germanContext.language),
                comment: ""
            ),
            "Bezahlen"
        )
    }

    // MARK: - completePaymentSession

    func testCompletePaymentSession_WithNoDismissAction_CompletesImmediately() async {
        sut.dismissAction = nil
        await sut.completePaymentSession()
        // Should complete without hanging
    }

    func testCompletePaymentSession_WithDismissAction_CallsDismissAndCompletes() async {
        var dismissCalled = false
        sut.dismissAction = { completion in
            dismissCalled = true
            completion()
        }
        await sut.completePaymentSession()
        XCTAssertTrue(dismissCalled)
    }

    func testCompletePaymentSession_ClearsDismissActionAfterCall() async {
        sut.dismissAction = { completion in
            completion()
        }
        XCTAssertNotNil(sut.dismissAction)
        await sut.completePaymentSession()
        XCTAssertNil(sut.dismissAction)
    }

    func testCompletePaymentSession_DismissAction_WaitsForCompletion() async {
        var completionCalled = false
        sut.dismissAction = { completion in
            // Simulate async dismissal
            DispatchQueue.main.async {
                completionCalled = true
                completion()
            }
        }
        await sut.completePaymentSession()
        XCTAssertTrue(completionCalled)
    }
}

// MARK: - PaymentSectionController Protocol Tests

@MainActor
class PaymentSectionControllerProtocolTests: BasePaymentSectionControllerTests {

    override func setUp() {
        super.setUp()
        let methodType = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            cardSchemes: CardBrand.allAvailable,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [methodType]
        mockMethodProvider.selectedMethod = methodType
        mockSectionProvider.preferConsentPayment = false
    }

    // MARK: - checkout button title

    func testCheckoutButtonTitle_OneOffSession_DefaultsPay() {
        // Default mock session is one-off with amount > 0 (shouldShowPayAsCta == true)
        mockSectionProvider.uiContext.requiredBillingContactFields = []
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()

        guard let anySectionController = mockManager.sectionControllers[.cardPaymentNew],
              let sectionController = anySectionController.embededSectionController as? NewCardPaymentSectionController else {
            XCTFail()
            return
        }

        XCTAssertEqual(sectionController.makeCheckoutButtonViewModel(checkoutAction: {}).title, "Pay")
    }

    func testCheckoutButtonTitle_RecurringSession_DefaultsConfirm() {
        let session = TestSessionFactory.recurringSession()
        mockMethodProvider.session = session
        mockSectionProvider.uiContext.requiredBillingContactFields = []
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()

        guard let anySectionController = mockManager.sectionControllers[.cardPaymentNew],
              let sectionController = anySectionController.embededSectionController as? NewCardPaymentSectionController else {
            XCTFail()
            return
        }

        XCTAssertEqual(sectionController.makeCheckoutButtonViewModel(checkoutAction: {}).title, "Confirm")
    }

    func testCheckoutButtonTitle_CustomTitle_OverridesDefault() {
        mockSectionProvider.uiContext.requiredBillingContactFields = []
        mockSectionProvider.uiContext.checkoutButtonConfiguration.title = "Subscribe"
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()

        guard let anySectionController = mockManager.sectionControllers[.cardPaymentNew],
              let sectionController = anySectionController.embededSectionController as? NewCardPaymentSectionController else {
            XCTFail()
            return
        }

        XCTAssertEqual(sectionController.makeCheckoutButtonViewModel(checkoutAction: {}).title, "Subscribe")
    }

    func testCheckoutButtonTitle_CustomTitle_OverridesRecurringDefault() {
        let session = TestSessionFactory.recurringSession()
        mockMethodProvider.session = session
        mockSectionProvider.uiContext.requiredBillingContactFields = []
        mockSectionProvider.uiContext.checkoutButtonConfiguration.title = "Donate"
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()

        guard let anySectionController = mockManager.sectionControllers[.cardPaymentNew],
              let sectionController = anySectionController.embededSectionController as? NewCardPaymentSectionController else {
            XCTFail()
            return
        }

        XCTAssertEqual(sectionController.makeCheckoutButtonViewModel(checkoutAction: {}).title, "Donate")
    }

    func testCheckoutButtonTitle_SubmitTypeOverridesSessionDefault() {
        mockSectionProvider.uiContext.requiredBillingContactFields = []
        mockSectionProvider.uiContext.checkoutButtonConfiguration.submitType = .book
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()

        guard let anySectionController = mockManager.sectionControllers[.cardPaymentNew],
              let sectionController = anySectionController.embededSectionController as? NewCardPaymentSectionController else {
            XCTFail()
            return
        }

        XCTAssertEqual(sectionController.makeCheckoutButtonViewModel(checkoutAction: {}).title, "Book")
    }

    func testCheckoutButtonTitle_CustomTitleOverridesSubmitType() {
        mockSectionProvider.uiContext.requiredBillingContactFields = []
        mockSectionProvider.uiContext.checkoutButtonConfiguration.title = "Pay now"
        mockSectionProvider.uiContext.checkoutButtonConfiguration.submitType = .save
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()

        guard let anySectionController = mockManager.sectionControllers[.cardPaymentNew],
              let sectionController = anySectionController.embededSectionController as? NewCardPaymentSectionController else {
            XCTFail()
            return
        }

        XCTAssertEqual(sectionController.makeCheckoutButtonViewModel(checkoutAction: {}).title, "Pay now")
    }
}
