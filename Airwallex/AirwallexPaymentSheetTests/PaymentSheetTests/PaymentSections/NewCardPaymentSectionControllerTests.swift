//
//  NewCardPaymentSectionControllerTests.swift
//  AirwallexPaymentSheetTests
//
//  Created by Weiping Li on 2025/4/14.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexPayment
@testable import AirwallexPaymentSheet
import UIKit
import XCTest

class NewCardPaymentSectionControllerTests: BasePaymentSectionControllerTests {
    
    var mockCard: Card!
    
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
        mockSectionProvider.preferConsentPayment = false
        // setup valid card info
        mockCard = Card(
            number: "4111111111111111",
            expiryMonth: "12",
            expiryYear: "2099",
            cvc: "333",
            name: "John Appleseed"
        )
    }
    
    private func getCardSectionController() -> NewCardPaymentSectionController? {
        guard let anySectionController = mockManager.sectionControllers[.cardPaymentNew],
              let cardSectionController = anySectionController.embededSectionController as? NewCardPaymentSectionController else {
            return nil
        }
        return cardSectionController
    }
    
    func testInit() {
        mockManager.performUpdates()
        guard let sectionController = getCardSectionController() else { XCTFail(); return }
        XCTAssertEqual(sectionController.section, PaymentSectionType.cardPaymentNew)
        XCTAssertFalse(sectionController.items.isEmpty)
        XCTAssertTrue(sectionController.items.contains(.consentToggle))
        mockMethodProvider.consents = []
        mockManager.performUpdates()
        XCTAssertFalse(sectionController.items.contains(.consentToggle))
    }
    
    func testInitWithAccordion() {
        mockSectionProvider.layout = .accordion
        mockManager.performUpdates()
        guard let sectionController = getCardSectionController() else { XCTFail(); return }
        XCTAssertEqual(sectionController.section, PaymentSectionType.cardPaymentNew)
        mockViewController.view.layoutIfNeeded()
        XCTAssertNotNil(sectionController.context.cellForItem(sectionController.sectionItem(.accordionKey)))
    }
    
    func testRequiredBillingFields_None() {
        mockSectionProvider.uiContext.requiredBillingContactFields = []
        mockManager.performUpdates()
        guard let sectionController = getCardSectionController() else { XCTFail(); return }
        XCTAssertFalse(sectionController.items.contains(.cardholderName))
        XCTAssertFalse(sectionController.items.contains(.billingFieldEmail))
        XCTAssertFalse(sectionController.items.contains(.billingFieldPhone))
        XCTAssertFalse(sectionController.items.contains(.billingFieldAddress))
        XCTAssertFalse(sectionController.items.contains(.billingFieldCountryCode))
    }
    
    func testRequiredBillingFields_AddressAndCountryCode() {
        mockSectionProvider.uiContext.requiredBillingContactFields = [.name, .address, .countryCode]
        mockManager.performUpdates()
        guard let sectionController = getCardSectionController() else { XCTFail(); return }
        XCTAssertTrue(sectionController.items.contains(.cardholderName))
        XCTAssertFalse(sectionController.items.contains(.billingFieldEmail))
        XCTAssertFalse(sectionController.items.contains(.billingFieldPhone))
        XCTAssertTrue(sectionController.items.contains(.billingFieldAddress))
        XCTAssertFalse(sectionController.items.contains(.billingFieldCountryCode))
    }
    
    func testRequiredBillingFields_EmailAndPhone() {
        mockSectionProvider.uiContext.requiredBillingContactFields = [.phone, .email, .countryCode]
        mockManager.performUpdates()
        guard let sectionController = getCardSectionController() else { XCTFail(); return }
        XCTAssertFalse(sectionController.items.contains(.cardholderName))
        XCTAssertTrue(sectionController.items.contains(.billingFieldEmail))
        XCTAssertTrue(sectionController.items.contains(.billingFieldPhone))
        XCTAssertFalse(sectionController.items.contains(.billingFieldAddress))
        XCTAssertTrue(sectionController.items.contains(.billingFieldCountryCode))
    }
    
    func testSaveCardToggle_OneOff() {
        let session = TestSessionFactory.session()
        mockSectionProvider.uiContext.requiredBillingContactFields = []
        mockMethodProvider.session = session
        
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()
        guard let sectionController = getCardSectionController() else { XCTFail(); return }
        XCTAssertTrue(sectionController.items.contains(.saveCardToggle))

        guard let cell = sectionController.context.cellForItem(sectionController.sectionItem(.saveCardToggle)) as? CheckBoxCell,
              let isSelected = cell.viewModel?.isSelected else {
            XCTFail()
            return
        }
        XCTAssertEqual(isSelected, mockSectionProvider.uiContext.autoSaveCardForFuturePayments)
    }
    
    func testSaveCardToggle_OneOff_noCustomerId() {
        let session = TestSessionFactory.session(paymentIntent: TestSessionFactory.paymentIntent(customerId: nil))
        mockSectionProvider.uiContext.requiredBillingContactFields = []
        mockMethodProvider.session = session
    
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()
        guard let sectionController = getCardSectionController() else { XCTFail(); return }
        XCTAssertFalse(sectionController.items.contains(.saveCardToggle))
        XCTAssertNil(sectionController.context.cellForItem(sectionController.sectionItem(.saveCardToggle)))
    }
    
    func testSaveCardToggle_OneOff_disableAutoSave() {
        let session = TestSessionFactory.session()
        mockSectionProvider.uiContext.autoSaveCardForFuturePayments = false
        mockSectionProvider.uiContext.requiredBillingContactFields = []
        mockMethodProvider.session = session
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()
        guard let sectionController = getCardSectionController() else { XCTFail(); return }
        XCTAssertTrue(sectionController.items.contains(.saveCardToggle))
    
        guard let cell = sectionController.context.cellForItem(sectionController.sectionItem(.saveCardToggle)) as? CheckBoxCell,
              let isSelected = cell.viewModel?.isSelected else {
            XCTFail()
            return
        }
        XCTAssertEqual(isSelected, mockSectionProvider.uiContext.autoSaveCardForFuturePayments)
    }
    
    func testSaveCardToggle_RecurringSession() {
        let session = TestSessionFactory.recurringSession()
        mockMethodProvider.session = session
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()
        guard let sectionController = getCardSectionController() else { XCTFail(); return }
        XCTAssertFalse(sectionController.items.contains(.saveCardToggle))
        XCTAssertNil(sectionController.context.cellForItem(sectionController.sectionItem(.saveCardToggle)))
    }
    
    func testSaveCardToggle_RecurringWithIntentSession() {
        let session = TestSessionFactory.session(
            paymentConsentOptions: PaymentConsentOptions(nextTriggeredBy: .customer)
        )
        mockMethodProvider.session = session
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()
        guard let sectionController = getCardSectionController() else { XCTFail(); return }
        XCTAssertFalse(sectionController.items.contains(.saveCardToggle))
        XCTAssertNil(sectionController.context.cellForItem(sectionController.sectionItem(.saveCardToggle)))
    }
    
    func testSaveCardToggle_toggleUnionPay() {
        let session = TestSessionFactory.session()
        mockSectionProvider.uiContext.requiredBillingContactFields = []
        mockMethodProvider.session = session
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()
        
        guard let sectionController = getCardSectionController() else { XCTFail(); return }
        XCTAssertTrue(sectionController.items.contains(.saveCardToggle))
        guard let toggleCell = sectionController.context.cellForItem(sectionController.sectionItem(.saveCardToggle)) as? CheckBoxCell else {
            XCTFail()
            return
        }
        XCTAssert(toggleCell.viewModel?.isSelected == true)
        toggleCell.viewModel?.toggleSelection()
        XCTAssert(toggleCell.viewModel?.isSelected == false)
        toggleCell.viewModel?.toggleSelection()

        guard let cardInfoCell = sectionController.context.cellForItem(sectionController.sectionItem(.cardInfo)) as? CardInfoCollectorCell else {
            XCTFail()
            return
        }
        let textField = UITextField()
        _ = cardInfoCell.viewModel?.cardNumberConfigurer.textField(
            textField,
            shouldChangeCharactersIn: NSRange(location: 0, length: 0),
            replacementString: "62"
        )
        (cardInfoCell.allFields.first as? CardNumberTextField)?.editingDidEnd(textField)
        XCTAssertTrue(sectionController.items.contains(.unionPayWarning))
    }
    
    func testReuseShippingInfo_All() {
        mockSectionProvider.uiContext.requiredBillingContactFields = [.address, .email, .name, .phone, ]
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()
        
        guard let sectionController = getCardSectionController() else { XCTFail(); return }
        guard let addressCell = sectionController.context.cellForItem(sectionController.sectionItem(.billingFieldAddress)) as? BillingInfoCell else {
            XCTFail()
            return
        }
        XCTAssert(addressCell.viewModel?.canReusePrefilledAddress == true)
        XCTAssert(addressCell.viewModel?.shouldReusePrefilledAddress == true)
        XCTAssertEqual(addressCell.viewModel?.countryConfigurer.country?.countryCode, mockShippingInfo.address?.countryCode)
        // AU's state is a dropdown — the dropdown's `selection.value` mirrors the prefilled
        // sub_key, while `stateConfigurer.text` would be the localized sub_label.
        XCTAssertEqual(addressCell.viewModel?.stateDropdownConfigurer?.selection?.value, mockShippingInfo.address?.state)
        XCTAssertEqual(addressCell.viewModel?.cityConfigurer.text, mockShippingInfo.address?.city)
        XCTAssertEqual(addressCell.viewModel?.zipConfigurer.text, mockShippingInfo.address?.postcode)

        guard let emailCell = sectionController.context.cellForItem(sectionController.sectionItem(.billingFieldEmail)) as? InfoCollectorCell else {
            XCTFail()
            return
        }
        XCTAssertEqual(emailCell.viewModel?.text, mockShippingInfo.email)
        
        guard let nameCell = sectionController.context.cellForItem(sectionController.sectionItem(.cardholderName)) as? InfoCollectorCell else {
            XCTFail()
            return
        }
        XCTAssertEqual(nameCell.viewModel?.text, mockShippingInfo.fullName)
        
        guard let phoneCell = sectionController.context.cellForItem(sectionController.sectionItem(.billingFieldPhone)) as? InfoCollectorCell else {
            XCTFail()
            return
        }
        XCTAssertEqual(phoneCell.viewModel?.text, mockShippingInfo.phoneNumber)
    }
        
    func testReuseShippingInfo_RequireCountryCode() {
        mockSectionProvider.uiContext.requiredBillingContactFields = [.countryCode]
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()
        
        guard let sectionController = getCardSectionController() else { XCTFail(); return }
        XCTAssertNil(sectionController.context.cellForItem(sectionController.sectionItem(.billingFieldAddress)))
        
        guard let countryCell = sectionController.context.cellForItem(sectionController.sectionItem(.billingFieldCountryCode)) as? CountrySelectionCell else {
            XCTFail()
            return
        }
        XCTAssertEqual(countryCell.viewModel?.country?.countryCode, mockShippingInfo.address?.countryCode)
    }
        
    func testReuseShippingInfo_IncompleteAddress() {
        mockSectionProvider.uiContext.requiredBillingContactFields = [.address]
        let address = mockShippingInfo.address
        installShippingInfo(ContactInfo(
            firstName: mockShippingInfo.firstName,
            lastName: mockShippingInfo.lastName,
            email: mockShippingInfo.email,
            phoneNumber: mockShippingInfo.phoneNumber,
            address: Address(
                countryCode: address?.countryCode,
                state: address?.state,
                city: address?.city,
                street: address?.street
            )
        ))
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()
        
        guard let sectionController = getCardSectionController() else { XCTFail(); return }
        guard let addressCell = sectionController.context.cellForItem(sectionController.sectionItem(.billingFieldAddress)) as? BillingInfoCell else {
            XCTFail()
            return
        }
        XCTAssert(addressCell.viewModel?.canReusePrefilledAddress == false)
        XCTAssert(addressCell.viewModel?.shouldReusePrefilledAddress == false)
        // can not fully reuse incomplete address info - the reuse toggle is invisible
        // but will still prefill with shipping info
        XCTAssertEqual(addressCell.viewModel?.countryConfigurer.country?.countryCode, mockShippingInfo.address?.countryCode)
        XCTAssertEqual(addressCell.viewModel?.stateDropdownConfigurer?.selection?.value, mockShippingInfo.address?.state)
        XCTAssertEqual(addressCell.viewModel?.cityConfigurer.text, mockShippingInfo.address?.city)
        XCTAssertEqual(addressCell.viewModel?.zipConfigurer.text, mockShippingInfo.address?.postcode)
    }

    func testReuseShippingInfo_ReuseToggle() {
        mockSectionProvider.uiContext.requiredBillingContactFields = [.address]
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()
    
        guard let sectionController = getCardSectionController() else { XCTFail(); return }
        guard let addressCell = sectionController.context.cellForItem(sectionController.sectionItem(.billingFieldAddress)) as? BillingInfoCell else {
            XCTFail()
            return
        }
        XCTAssert(addressCell.viewModel?.canReusePrefilledAddress == true)
        XCTAssert(addressCell.viewModel?.shouldReusePrefilledAddress == true)
    
        addressCell.viewModel?.toggleReuseSelection()
        mockViewController.view.layoutIfNeeded()
        XCTAssert(addressCell.viewModel?.canReusePrefilledAddress == true)
        XCTAssert(addressCell.viewModel?.shouldReusePrefilledAddress == false)
    }
        
    func testCheckoutValidation_InvalidCardInfo_ShowsInlineErrors() {
        mockSectionProvider.uiContext.requiredBillingContactFields = []
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()
        guard let sectionController = getCardSectionController() else { XCTFail(); return }
        guard let cardInfoCell = sectionController.context.cellForItem(sectionController.sectionItem(.cardInfo)) as? CardInfoCollectorCell else {
            XCTFail()
            return
        }

        guard let checkoutButtonCell = sectionController.context.cellForItem(sectionController.sectionItem(.checkoutButton)) as? CheckoutButtonCell else {
            XCTFail()
            return
        }

        // Invalid card number should show inline error (not alert)
        cardInfoCell.viewModel?.cardNumberConfigurer.text = "4111"
        cardInfoCell.viewModel?.expireDataConfigurer.text = "\(mockCard.expiryMonth!)/\(mockCard.expiryYear!.suffix(2))"
        cardInfoCell.viewModel?.cvcConfigurer.text = mockCard.cvc
        checkoutButtonCell.viewModel?.checkoutAction()
        // Validation failures now show inline errors instead of alerts
        XCTAssertNotNil(cardInfoCell.viewModel?.cardNumberConfigurer.errorHint)
    }

    // MARK: - Checkout Tests

    func testCheckout_ValidCard_CallsConfirmCardPayment() async {
        let mockProviders = mockSectionProvider.configureMockCheckoutProviders()
        mockSectionProvider.uiContext.requiredBillingContactFields = []
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()

        guard let sectionController = getCardSectionController() else { XCTFail(); return }
        guard let cardInfoCell = sectionController.context.cellForItem(sectionController.sectionItem(.cardInfo)) as? CardInfoCollectorCell else {
            XCTFail()
            return
        }

        // Set valid card info
        cardInfoCell.viewModel?.cardNumberConfigurer.text = mockCard.number
        cardInfoCell.viewModel?.expireDataConfigurer.text = "\(mockCard.expiryMonth!)/\(mockCard.expiryYear!.suffix(2))"
        cardInfoCell.viewModel?.cvcConfigurer.text = mockCard.cvc

        guard let checkoutButtonCell = sectionController.context.cellForItem(sectionController.sectionItem(.checkoutButton)) as? CheckoutButtonCell else {
            XCTFail()
            return
        }

        checkoutButtonCell.viewModel?.checkoutAction()
        await waitUntilTrue { mockProviders.confirmCardPaymentCalled }

        XCTAssertTrue(mockProviders.confirmCardPaymentCalled)
        XCTAssertEqual(mockProviders.confirmCardPaymentCard?.number, mockCard.number)
    }

    func testCheckout_ValidCard_ForwardsResultToDelegate() async {
        let mockProviders = mockSectionProvider.configureMockCheckoutProviders()
        mockProviders.cardPaymentResult = .success(consentId: "cst_sheet")
        let resultDelegate = MockPaymentResultDelegate()
        mockSectionProvider.uiContext.onPaymentResult = { _, result in resultDelegate.record(result) }
        mockSectionProvider.uiContext.requiredBillingContactFields = []
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()

        guard let sectionController = getCardSectionController() else { XCTFail(); return }
        guard let cardInfoCell = sectionController.context.cellForItem(sectionController.sectionItem(.cardInfo)) as? CardInfoCollectorCell else {
            XCTFail()
            return
        }
        cardInfoCell.viewModel?.cardNumberConfigurer.text = mockCard.number
        cardInfoCell.viewModel?.expireDataConfigurer.text = "\(mockCard.expiryMonth!)/\(mockCard.expiryYear!.suffix(2))"
        cardInfoCell.viewModel?.cvcConfigurer.text = mockCard.cvc

        guard let checkoutButtonCell = sectionController.context.cellForItem(sectionController.sectionItem(.checkoutButton)) as? CheckoutButtonCell else {
            XCTFail()
            return
        }
        checkoutButtonCell.viewModel?.checkoutAction()
        await waitUntilTrue { resultDelegate.result?.isSuccess == true }

        XCTAssertTrue(resultDelegate.result?.isSuccess == true)
        XCTAssertEqual(resultDelegate.consentId, "cst_sheet")
        XCTAssertNil(resultDelegate.error)
    }

    func testCheckout_ValidCard_PassesCorrectSaveCardFlag() async {
        let mockProviders = mockSectionProvider.configureMockCheckoutProviders()

        let session = TestSessionFactory.session()
        mockSectionProvider.uiContext.requiredBillingContactFields = []
        mockMethodProvider.session = session

        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()

        guard let sectionController = getCardSectionController() else { XCTFail(); return }
        guard let cardInfoCell = sectionController.context.cellForItem(sectionController.sectionItem(.cardInfo)) as? CardInfoCollectorCell else {
            XCTFail()
            return
        }

        // Set valid card info
        cardInfoCell.viewModel?.cardNumberConfigurer.text = mockCard.number
        cardInfoCell.viewModel?.expireDataConfigurer.text = "\(mockCard.expiryMonth!)/\(mockCard.expiryYear!.suffix(2))"
        cardInfoCell.viewModel?.cvcConfigurer.text = mockCard.cvc

        guard let checkoutButtonCell = sectionController.context.cellForItem(sectionController.sectionItem(.checkoutButton)) as? CheckoutButtonCell else {
            XCTFail()
            return
        }

        checkoutButtonCell.viewModel?.checkoutAction()
        await waitUntilTrue { mockProviders.confirmCardPaymentCalled }

        XCTAssertTrue(mockProviders.confirmCardPaymentCalled)
        XCTAssertEqual(mockProviders.confirmCardPaymentSaveCard, true)
    }

    func testCheckoutSession_EnabledDoesNotSaveThroughTheToggle() async {
        await assertCheckoutSave(
            mode: .enabled,
            autoSave: false,
            showsToggle: false,
            saveCard: nil
        )
    }

    func testCheckoutSession_DisabledDoesNotSave() async {
        await assertCheckoutSave(
            mode: .disabled,
            autoSave: true,
            showsToggle: false,
            saveCard: nil
        )
    }

    func testCheckoutSession_MissingSaveModeCollectsConsent() async {
        await assertCheckoutSave(
            mode: nil,
            autoSave: true,
            showsToggle: true,
            saveCard: true
        )
    }

    func testCheckoutSession_CollectConsentStartsUnselectedWhenAutoSaveIsOff() async {
        await assertCheckoutSave(
            mode: .collectConsent,
            autoSave: false,
            showsToggle: true,
            saveCard: false
        )
    }

    func testCheckoutSession_CollectConsentStartsSelectedWhenAutoSaveIsOn() async {
        await assertCheckoutSave(
            mode: .collectConsent,
            autoSave: true,
            showsToggle: true,
            saveCard: true
        )
    }

    func testCheckoutSession_EnabledWithoutCustomerDoesNotSave() async {
        await assertCheckoutSave(
            mode: .enabled,
            customerId: nil,
            autoSave: true,
            showsToggle: false,
            saveCard: nil
        )
    }

    func testCheckoutSession_EnabledRecurringDoesNotSave() async {
        await assertCheckoutSave(
            checkoutMode: .setup,
            mode: .enabled,
            autoSave: true,
            showsToggle: false,
            saveCard: nil
        )
    }

    func testCheckoutSession_CollectConsentShowsUnionPayWarningWithToggle() {
        mockSectionProvider.uiContext.autoSaveCardForFuturePayments = true
        mockSectionProvider.uiContext.requiredBillingContactFields = []
        mockMethodProvider.session = makeCheckoutSession(saveMode: .collectConsent)
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()

        guard let sectionController = getCardSectionController() else { XCTFail(); return }
        XCTAssertTrue(sectionController.items.contains(.saveCardToggle))
        guard let cardInfoCell = sectionController.context.cellForItem(sectionController.sectionItem(.cardInfo)) as? CardInfoCollectorCell else {
            XCTFail()
            return
        }
        let textField = UITextField()
        _ = cardInfoCell.viewModel?.cardNumberConfigurer.textField(
            textField,
            shouldChangeCharactersIn: NSRange(location: 0, length: 0),
            replacementString: "62"
        )
        (cardInfoCell.allFields.first as? CardNumberTextField)?.editingDidEnd(textField)
        XCTAssertTrue(sectionController.items.contains(.unionPayWarning))
    }

    private func assertCheckoutSave(
        checkoutMode: CheckoutSessionResponse.Mode = .payment,
        mode: CheckoutSessionResponse.PaymentMethodSave.Mode?,
        customerId: String? = "cus_checkout",
        autoSave: Bool,
        showsToggle: Bool,
        saveCard: Bool?
    ) async {
        let mockProviders = mockSectionProvider.configureMockCheckoutProviders()
        mockSectionProvider.uiContext.autoSaveCardForFuturePayments = autoSave
        mockSectionProvider.uiContext.requiredBillingContactFields = []
        mockMethodProvider.session = makeCheckoutSession(
            checkoutMode: checkoutMode,
            customerId: customerId,
            saveMode: mode
        )
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()

        guard let sectionController = getCardSectionController() else { XCTFail(); return }
        XCTAssertEqual(sectionController.items.contains(.saveCardToggle), showsToggle)
        if showsToggle {
            guard let cell = sectionController.context.cellForItem(sectionController.sectionItem(.saveCardToggle)) as? CheckBoxCell else {
                XCTFail()
                return
            }
            XCTAssertEqual(cell.viewModel?.isSelected, autoSave)
        }

        guard let cardInfoCell = sectionController.context.cellForItem(sectionController.sectionItem(.cardInfo)) as? CardInfoCollectorCell,
              let checkoutButtonCell = sectionController.context.cellForItem(sectionController.sectionItem(.checkoutButton)) as? CheckoutButtonCell else {
            XCTFail()
            return
        }
        cardInfoCell.viewModel?.cardNumberConfigurer.text = mockCard.number
        cardInfoCell.viewModel?.expireDataConfigurer.text = "\(mockCard.expiryMonth!)/\(mockCard.expiryYear!.suffix(2))"
        cardInfoCell.viewModel?.cvcConfigurer.text = mockCard.cvc
        checkoutButtonCell.viewModel?.checkoutAction()
        await waitUntilTrue { mockProviders.confirmCardPaymentCalled }
        XCTAssertEqual(mockProviders.confirmCardPaymentSaveCard, saveCard)
    }

    func testCheckoutSession_CreateBillingInfoMergesPrefilledCustomer() async {
        let mockProviders = mockSectionProvider.configureMockCheckoutProviders()
        let prefilledAddress = Address(
            countryCode: "US",
            state: "CA",
            city: "San Francisco",
            street: "1 Market St",
            postcode: "94105"
        )
        let prefilledCustomer = ContactInfo(
            firstName: "Jane",
            lastName: "Buyer",
            email: "prefilled@example.com",
            phoneNumber: "+14155550100",
            address: prefilledAddress
        )
        mockSectionProvider.uiContext.requiredBillingContactFields = [.email]
        mockMethodProvider.session = makeCheckoutSession(saveMode: .disabled, customer: prefilledCustomer)
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()

        guard let sectionController = getCardSectionController(),
              let cardInfoCell = sectionController.context.cellForItem(sectionController.sectionItem(.cardInfo)) as? CardInfoCollectorCell,
              let checkoutButtonCell = sectionController.context.cellForItem(sectionController.sectionItem(.checkoutButton)) as? CheckoutButtonCell else {
            XCTFail()
            return
        }
        sectionController.viewModelForEmail?.text = "updated@example.com"
        cardInfoCell.viewModel?.cardNumberConfigurer.text = mockCard.number
        cardInfoCell.viewModel?.expireDataConfigurer.text = "\(mockCard.expiryMonth!)/\(mockCard.expiryYear!.suffix(2))"
        cardInfoCell.viewModel?.cvcConfigurer.text = mockCard.cvc
        checkoutButtonCell.viewModel?.checkoutAction()

        await waitUntilTrue { mockProviders.confirmCardPaymentCalled }
        let billing = mockProviders.confirmCardPaymentCard?.billing
        XCTAssertEqual(billing?.firstName, "Jane")
        XCTAssertEqual(billing?.lastName, "Buyer")
        XCTAssertEqual(billing?.email, "updated@example.com")
        XCTAssertEqual(billing?.phoneNumber, "+14155550100")
        XCTAssertEqual(billing?.address, prefilledAddress)
    }

    private func makeCheckoutSession(
        checkoutMode: CheckoutSessionResponse.Mode = .payment,
        customerId: String? = "cus_checkout",
        saveMode: CheckoutSessionResponse.PaymentMethodSave.Mode?,
        nextTriggeredBy: NextTriggerBy? = nil,
        descriptor: String? = nil,
        locale: String? = nil,
        customer: ContactInfo? = nil
    ) -> Session {
        let paymentMethodSave: CheckoutSessionResponse.PaymentMethodSave? =
            (saveMode != nil || nextTriggeredBy != nil)
                ? CheckoutSessionResponse.PaymentMethodSave(mode: saveMode, nextTriggeredBy: nextTriggeredBy)
                : nil
        let response = CheckoutSessionResponse(
            sellerId: "seller",
            mode: checkoutMode,
            status: .requested,
            expiresAt: "2026-10-26T00:00:00Z",
            configuration: .init(
                paymentOptions: .init(
                    paymentMethodSave: paymentMethodSave
                )
            ),
            dataCollection: .init(),
            locale: locale,
            currency: "AUD",
            clientSecret: "secret",
            customerId: customerId,
            customer: customer,
            paymentIntentData: descriptor.map { .init(descriptor: $0) },
            availablePaymentMethods: [
                PaymentMethodTypeConfig(
                    name: PaymentMethodKeys.card,
                    displayName: "Card",
                    transactionMode: .oneOff,
                    cardSchemes: CardBrand.allAvailable,
                    resources: .init()
                )
            ]
        )
        let session = Session(checkoutToken: "checkout-token")
        session.apply(response)
        return session
    }

    func testMITConsentCopy_CollectConsentCustomer_UsesDefaultSaveCopyAndNoNotice() {
        for trigger: NextTriggerBy? in [.customer, nil] {
            mockMethodProvider.session = makeCheckoutSession(
                saveMode: .collectConsent,
                nextTriggeredBy: trigger,
                descriptor: "Acme Store"
            )
            mockManager.performUpdates()
            mockViewController.view.layoutIfNeeded()

            guard let sectionController = getCardSectionController(),
                  let cell = sectionController.context.cellForItem(sectionController.sectionItem(.saveCardToggle)) as? CheckBoxCell else {
                XCTFail()
                return
            }
            XCTAssertEqual(cell.viewModel?.boxInfo, "Save my card for future payments")
            XCTAssertFalse(sectionController.items.contains(.mitConsentNotice))
        }
    }

    func testMITConsentCopy_CollectConsentMerchant_WithBusinessName() {
        mockMethodProvider.session = makeCheckoutSession(
            saveMode: .collectConsent,
            nextTriggeredBy: .merchant,
            descriptor: "Acme Store"
        )
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()

        guard let sectionController = getCardSectionController(),
              let cell = sectionController.context.cellForItem(sectionController.sectionItem(.saveCardToggle)) as? CheckBoxCell else {
            XCTFail()
            return
        }
        XCTAssertEqual(
            cell.viewModel?.boxInfo,
            "By checking this box, you authorise Acme Store to charge this card for this and future payments in accordance with their terms."
        )
        XCTAssertFalse(sectionController.items.contains(.mitConsentNotice))
    }

    func testMITConsentCopy_CollectConsentMerchant_WithoutBusinessName_InterpolatesEmptyString() {
        mockMethodProvider.session = makeCheckoutSession(
            saveMode: .collectConsent,
            nextTriggeredBy: .merchant
        )
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()

        guard let sectionController = getCardSectionController(),
              let cell = sectionController.context.cellForItem(sectionController.sectionItem(.saveCardToggle)) as? CheckBoxCell else {
            XCTFail()
            return
        }
        XCTAssertEqual(
            cell.viewModel?.boxInfo,
            "By checking this box, you authorise  to charge this card for this and future payments in accordance with their terms."
        )
        XCTAssertFalse(sectionController.items.contains(.mitConsentNotice))
    }

    func testMITConsentNotice_EnabledMerchant_WithBusinessName() {
        mockMethodProvider.session = makeCheckoutSession(
            saveMode: .enabled,
            nextTriggeredBy: .merchant,
            descriptor: "Acme Store"
        )
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()

        guard let sectionController = getCardSectionController() else { XCTFail(); return }
        XCTAssertFalse(sectionController.items.contains(.saveCardToggle))
        XCTAssertEqual(sectionController.items.last, .mitConsentNotice)
        guard let buttonIndex = sectionController.items.firstIndex(of: .checkoutButton),
              let noticeIndex = sectionController.items.firstIndex(of: .mitConsentNotice),
              let cell = sectionController.context.cellForItem(sectionController.sectionItem(.mitConsentNotice)) as? ConsentNoticeCell else {
            XCTFail()
            return
        }
        XCTAssertEqual(noticeIndex, buttonIndex + 1)
        XCTAssertEqual(
            cell.viewModel,
            "By confirming, you authorise Acme Store to charge this card for this and future payments in accordance with their terms."
        )
    }

    func testMITConsentNotice_EnabledMerchant_FallsBackToJWTBusinessName() {
        let jwt = "eyJhbGciOiJIUzI1NiJ9.eyJidXNpbmVzc19uYW1lIjoiSldUIE1lcmNoYW50In0.sig"
        let intent = PaymentIntent(
            id: "int_1",
            status: .requiresPaymentMethod,
            amount: 10,
            currency: "AUD",
            customerId: "cus_1",
            clientSecret: jwt
        )
        mockMethodProvider.session = Session(
            paymentIntent: intent,
            countryCode: "AU",
            paymentConsentOptions: PaymentConsentOptions(nextTriggeredBy: .merchant)
        )
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()

        guard let sectionController = getCardSectionController(),
              let cell = sectionController.context.cellForItem(sectionController.sectionItem(.mitConsentNotice)) as? ConsentNoticeCell else {
            XCTFail()
            return
        }
        XCTAssertEqual(
            cell.viewModel,
            "By confirming, you authorise JWT Merchant to charge this card for this and future payments in accordance with their terms."
        )
    }

    func testMITConsentNotice_EnabledMerchant_WithoutBusinessName_InterpolatesEmptyString() {
        mockMethodProvider.session = makeCheckoutSession(
            saveMode: .enabled,
            nextTriggeredBy: .merchant
        )
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()

        guard let sectionController = getCardSectionController(),
              let cell = sectionController.context.cellForItem(sectionController.sectionItem(.mitConsentNotice)) as? ConsentNoticeCell else {
            XCTFail()
            return
        }
        XCTAssertFalse(sectionController.items.contains(.saveCardToggle))
        XCTAssertEqual(sectionController.items.last, .mitConsentNotice)
        XCTAssertEqual(
            cell.viewModel,
            "By confirming, you authorise  to charge this card for this and future payments in accordance with their terms."
        )
    }

    func testMITConsentNotice_SetupMerchantAndDefault_ShowsNoticeAfterCheckoutButton() {
        for trigger: NextTriggerBy? in [.merchant, nil] {
            mockMethodProvider.session = makeCheckoutSession(
                checkoutMode: .setup,
                saveMode: nil,
                nextTriggeredBy: trigger,
                descriptor: "Acme Store"
            )
            mockManager.performUpdates()
            mockViewController.view.layoutIfNeeded()

            guard let sectionController = getCardSectionController(),
                  let cell = sectionController.context.cellForItem(sectionController.sectionItem(.mitConsentNotice)) as? ConsentNoticeCell else {
                XCTFail()
                return
            }
            XCTAssertFalse(sectionController.items.contains(.saveCardToggle))
            XCTAssertEqual(
                cell.viewModel,
                "By confirming, you authorise Acme Store to charge this card for this and future payments in accordance with their terms."
            )
        }
    }

    func testMITConsentNotice_HiddenForCustomerTriggerDisabledOrMissingCustomer() {
        let cases: [Session] = [
            makeCheckoutSession(saveMode: .enabled, nextTriggeredBy: .customer, descriptor: "Acme Store"),
            makeCheckoutSession(saveMode: .enabled, nextTriggeredBy: nil, descriptor: "Acme Store"),
            makeCheckoutSession(checkoutMode: .setup, saveMode: nil, nextTriggeredBy: .customer, descriptor: "Acme Store"),
            makeCheckoutSession(customerId: nil, saveMode: .enabled, nextTriggeredBy: .merchant, descriptor: "Acme Store"),
            makeCheckoutSession(saveMode: .disabled, nextTriggeredBy: .merchant, descriptor: "Acme Store"),
        ]

        for session in cases {
            mockMethodProvider.session = session
            mockManager.performUpdates()
            mockViewController.view.layoutIfNeeded()

            guard let sectionController = getCardSectionController() else { XCTFail(); return }
            XCTAssertFalse(sectionController.items.contains(.saveCardToggle))
            XCTAssertFalse(sectionController.items.contains(.mitConsentNotice))
        }
    }

    func testMITConsentCopy_ThaiLocaleReplacesAllPlaceholders() {
        mockMethodProvider.session = makeCheckoutSession(
            saveMode: .enabled,
            nextTriggeredBy: .merchant,
            descriptor: "Acme",
            locale: "th"
        )
        mockSectionProvider.uiContext.apply(.init(), language: .thai)
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()

        guard let sectionController = getCardSectionController(),
              let cell = sectionController.context.cellForItem(sectionController.sectionItem(.mitConsentNotice)) as? ConsentNoticeCell else {
            XCTFail()
            return
        }
        XCTAssertEqual(
            cell.viewModel,
            "การยืนยันถือว่าคุณอนุญาตให้ Acme เรียกเก็บเงินจากบัตรนี้สำหรับการชำระเงินนี้และการชำระเงินในอนาคตตามข้อกำหนดของ Acme"
        )
    }

    func testCheckout_Embedded_InvalidCard_NotifiesDelegateOfValidationFailure() async {
        let mockDelegate = MockValidationFailureDelegate()
        await mockSectionProvider.simulateEmbeddedMode(delegate: mockDelegate)
        mockSectionProvider.uiContext.requiredBillingContactFields = []
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()

        guard let sectionController = getCardSectionController() else { XCTFail(); return }
        guard let cardInfoCell = sectionController.context.cellForItem(sectionController.sectionItem(.cardInfo)) as? CardInfoCollectorCell else {
            XCTFail()
            return
        }

        // Set invalid card info to trigger validation failure
        cardInfoCell.viewModel?.cardNumberConfigurer.text = "4111"
        cardInfoCell.viewModel?.expireDataConfigurer.text = "\(mockCard.expiryMonth!)/\(mockCard.expiryYear!.suffix(2))"
        cardInfoCell.viewModel?.cvcConfigurer.text = mockCard.cvc

        guard let checkoutButtonCell = sectionController.context.cellForItem(sectionController.sectionItem(.checkoutButton)) as? CheckoutButtonCell else {
            XCTFail()
            return
        }

        checkoutButtonCell.viewModel?.checkoutAction()

        XCTAssertTrue(mockDelegate.validationFailedCalled)
        XCTAssertNotNil(mockDelegate.validationFailedView)
    }

    func testCardNumberViewModelIncludesMaestroWhenMastercardSupported() {
        let mastercardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "Card",
            transactionMode: .oneOff,
            cardSchemes: [.visa, .mastercard],
            resources: .init()
        )
        mockMethodProvider.methods = [mastercardMethod]
        mockMethodProvider.selectedMethod = mastercardMethod
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()

        guard let sectionController = getCardSectionController(),
              let cardInfoCell = sectionController.context.cellForItem(sectionController.sectionItem(.cardInfo)) as? CardInfoCollectorCell else {
            XCTFail()
            return
        }
        XCTAssertEqual(cardInfoCell.viewModel?.cardNumberConfigurer.supportedBrands, [.visa, .mastercard, .maestro])
    }

    func testCardNumberViewModelOmitsMaestroWithoutMastercard() {
        let visaAmexMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "Card",
            transactionMode: .oneOff,
            cardSchemes: [.visa, .amex],
            resources: .init()
        )
        mockMethodProvider.methods = [visaAmexMethod]
        mockMethodProvider.selectedMethod = visaAmexMethod
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()

        guard let sectionController = getCardSectionController(),
              let cardInfoCell = sectionController.context.cellForItem(sectionController.sectionItem(.cardInfo)) as? CardInfoCollectorCell else {
            XCTFail()
            return
        }
        XCTAssertEqual(cardInfoCell.viewModel?.cardNumberConfigurer.supportedBrands, [.visa, .amex])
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

// MARK: - Item Identifiers (mirroring NewCardPaymentSectionController)
private extension String {
    static let accordionKey = "accordionKey"
    static let consentToggle = "consentToggle"
    static let cardInfo = "cardInfo"
    static let checkoutButton = "checkoutButton"
    static let mitConsentNotice = "mitConsentNotice"
    static let saveCardToggle = "saveCardToggle"
    static let unionPayWarning = "unionPayWarning"
    static let cardholderName = "cardholderName"
    static let billingFieldEmail = "billingFieldEmail"
    static let billingFieldPhone = "billingFieldPhone"
    static let billingFieldAddress = "billingFieldAddress"
    static let billingFieldCountryCode = "billingFieldCountryCode"
}
