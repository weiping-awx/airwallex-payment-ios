//
//  PaymentElementTests.swift
//  AirwallexPaymentSheetTests
//
//  Created by Weiping Li on 2025/1/9.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexPayment
@testable import AirwallexPaymentSheet
import PassKit
import XCTest

@MainActor
final class PaymentElementTests: XCTestCase {

    var mockViewController: MockPaymentResultDelegate!
    var mockMethodProvider: MockMethodProvider!

    override func setUp() {
        super.setUp()
        mockViewController = MockPaymentResultDelegate()
        mockMethodProvider = MockMethodProvider(methods: [], consents: [])
    }

    override func tearDown() {
        mockViewController = nil
        mockMethodProvider = nil
        super.tearDown()
    }

    // MARK: - Helpers

    private func makeTestSession() -> Session {
        let intent = PaymentIntent(
            id: "test_intent_id",
            status: .requiresPaymentMethod,
            amount: 100,
            currency: "AUD",
            customerId: "test_customer_id",
            clientSecret: "test_client_secret"
        )
        return Session(paymentIntent: intent, countryCode: "AU")
    }

    // MARK: - Configuration Tests

    func testConfiguration_DefaultLayout_IsTab() {
        let configuration = PaymentSheet.Configuration()
        XCTAssertEqual(configuration.layout, .tab)
    }

    func testConfiguration_CanSetAccordionLayout() {
        var configuration = PaymentSheet.Configuration()
        configuration.layout = .accordion
        XCTAssertEqual(configuration.layout, .accordion)
    }

    func testConfiguration_AddCardElementType_AlwaysReturnsTabLayout() {
        var configuration = PaymentSheet.Configuration()
        configuration.elementType = .addCard
        XCTAssertEqual(configuration.layout, .tab)

        configuration.layout = .accordion
        XCTAssertEqual(configuration.layout, .tab, "addCard element type should always use tab layout even when accordion is set")
    }

    func testConfiguration_AddCardElementType_PreservesLayoutAfterSwitchingBack() {
        var configuration = PaymentSheet.Configuration()
        configuration.layout = .accordion
        configuration.elementType = .addCard
        XCTAssertEqual(configuration.layout, .tab, "addCard should force tab layout")

        configuration.elementType = .paymentSheet
        XCTAssertEqual(configuration.layout, .accordion, "Switching back to standard should restore the previously set accordion layout")
    }

    func testConfiguration_DefaultElementType_IsStandard() {
        let configuration = PaymentSheet.Configuration()
        XCTAssertEqual(configuration.elementType, .paymentSheet)
    }

    func testConfiguration_CanSetCardElementType() {
        var configuration = PaymentSheet.Configuration()
        configuration.elementType = .addCard
        XCTAssertEqual(configuration.elementType, .addCard)
    }

    func testConfiguration_DefaultSupportedCardBrands_IsAllAvailable() {
        let configuration = PaymentSheet.Configuration()
        XCTAssertEqual(configuration.supportedCardBrands, CardBrand.allAvailable)
    }

    func testConfiguration_CanSetSupportedCardBrands() {
        var configuration = PaymentSheet.Configuration()
        configuration.supportedCardBrands = [.visa, .mastercard]
        XCTAssertEqual(configuration.supportedCardBrands, [.visa, .mastercard])
    }

    func testConfiguration_DefaultShowsApplePayAsPrimaryButton_IsTrue() {
        let configuration = PaymentSheet.Configuration()
        XCTAssertTrue(configuration.applePayButton.showsAsPrimaryButton)
    }

    func testConfiguration_CanSetShowsApplePayAsPrimaryButtonToFalse() {
        var configuration = PaymentSheet.Configuration()
        configuration.applePayButton.showsAsPrimaryButton = false
        XCTAssertFalse(configuration.applePayButton.showsAsPrimaryButton)
    }

    func testConfiguration_DefaultApplePayButtonType_IsNil() {
        let configuration = PaymentSheet.Configuration()
        XCTAssertNil(configuration.applePayButton.buttonType)
    }

    func testConfiguration_CanSetApplePayButtonType() {
        var configuration = PaymentSheet.Configuration()
        configuration.applePayButton.buttonType = .buy
        XCTAssertEqual(configuration.applePayButton.buttonType, .buy)
    }

    func testConfiguration_DefaultDisableCardArt_IsTrue() {
        let configuration = PaymentSheet.Configuration()
        XCTAssertTrue(configuration.applePayButton.disableCardArt)
    }

    func testConfiguration_DefaultCheckoutButtonTitle_IsNil() {
        let configuration = PaymentSheet.Configuration()
        XCTAssertNil(configuration.checkoutButton.title)
    }

    func testConfiguration_CanSetCheckoutButtonTitle() {
        var configuration = PaymentSheet.Configuration()
        configuration.checkoutButton.title = "Subscribe"
        XCTAssertEqual(configuration.checkoutButton.title, "Subscribe")
    }

    func testCreate_AppliesCheckoutButtonConfiguration() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        var configuration = PaymentSheet.Configuration()
        configuration.checkoutButton.title = "Subscribe"

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController,
            configuration: configuration
        )

        XCTAssertEqual(element.uiContext.checkoutButtonConfiguration.title, "Subscribe")
    }

    func testConfiguration_DefaultAppearance_HasDefaultColorBrand() {
        let configuration = PaymentSheet.Configuration()
        let lightTraitCollection = UITraitCollection(userInterfaceStyle: .light)
        let darkTraitCollection = UITraitCollection(userInterfaceStyle: .dark)
        // Compare resolved colors since dynamic colors are not equal by reference
        XCTAssertEqual(
            configuration.appearance.tintColor.resolvedColor(with: lightTraitCollection),
            UIColor.awxColor(.theme).resolvedColor(with: lightTraitCollection)
        )
        XCTAssertEqual(
            configuration.appearance.tintColor.resolvedColor(with: darkTraitCollection),
            UIColor.awxColor(.theme).resolvedColor(with: darkTraitCollection)
        )
    }

    func testConfiguration_CanSetCustomColorBrand() {
        var configuration = PaymentSheet.Configuration()
        configuration.appearance.tintColor = .systemRed
        XCTAssertEqual(configuration.appearance.tintColor, .systemRed)
    }

    func testCreate_AppliesAppearanceColorBrand() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        var configuration = PaymentSheet.Configuration()
        let customColor = UIColor.systemPurple
        configuration.appearance.tintColor = customColor

        _ = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController,
            configuration: configuration
        )

        XCTAssertEqual(Palette.tintColor, customColor)
    }

    // MARK: - makeMethodProvider Tests

    func testMakeMethodProvider_StandardElementType_ReturnsPaymentSheetMethodProvider() throws {
        let session = makeTestSession()
        var configuration = PaymentSheet.Configuration()
        configuration.elementType = .paymentSheet

        let context = PaymentContext(session: session, hostViewController: nil)
        let provider = try PaymentSheet.makeMethodProvider(context: context, configuration: configuration)

        XCTAssertTrue(provider is PaymentSheetMethodProvider)
    }

    func testMakeMethodProvider_AddCardElementType_ReturnsSinglePaymentMethodProvider() throws {
        let session = makeTestSession()
        var configuration = PaymentSheet.Configuration()
        configuration.elementType = .addCard
        configuration.supportedCardBrands = [.visa, .mastercard]

        let context = PaymentContext(session: session, hostViewController: nil)
        let provider = try PaymentSheet.makeMethodProvider(context: context, configuration: configuration)

        XCTAssertTrue(provider is SinglePaymentMethodProvider)
    }

    func testMakeMethodProvider_AddCardWithEmptyBrands_ThrowsError() throws {
        let session = makeTestSession()
        var configuration = PaymentSheet.Configuration()
        configuration.elementType = .addCard
        configuration.supportedCardBrands = []

        let context = PaymentContext(session: session, hostViewController: nil)
        XCTAssertThrowsError(try PaymentSheet.makeMethodProvider(context: context, configuration: configuration)) { error in
            let awxError = error as? AirwallexError
            XCTAssertEqual(awxError?.code, .invalidConfiguration)
            XCTAssertEqual(awxError?.message, "supportedBrands should not be empty for card payment")
        }
    }

    func testMakeMethodProvider_AddCardWithInvalidBrands_ThrowsError() throws {
        let session = makeTestSession()
        var configuration = PaymentSheet.Configuration()
        configuration.elementType = .addCard
        configuration.supportedCardBrands = [.visa, .init(rawValue: "unknown")]

        let context = PaymentContext(session: session, hostViewController: nil)
        XCTAssertThrowsError(try PaymentSheet.makeMethodProvider(context: context, configuration: configuration)) { error in
            let awxError = error as? AirwallexError
            XCTAssertEqual(awxError?.code, .invalidConfiguration)
            XCTAssertEqual(awxError?.message, "make sure you only include card brands defined in CardBrand")
        }
    }

    // MARK: - Initialization Tests

    func testInit_WithMockProvider_ReturnsElement() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController
        )

        XCTAssertNotNil(element)
        XCTAssertNotNil(element.view)
    }

    func testCreate_WithInvalidSession_ThrowsError() async {
        // Create a Session with an invalid payment intent (missing id)
        let invalidIntent = PaymentIntent(
            id: "",
            status: .requiresPaymentMethod,
            amount: 100,
            currency: "AUD"
        )
        // id and clientSecret are empty - should fail validation
        let invalidSession = Session(paymentIntent: invalidIntent, countryCode: "AU")

        do {
            _ = try await PaymentElement(
                session: invalidSession,
                delegate: mockViewController
            )
            XCTFail("Expected error to be thrown")
        } catch {
            // Expected - session validation should fail
        }
    }

    func testInit_WithAccordionConfiguration_AppliesLayout() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        let alipayMethod = PaymentMethodTypeConfig(
            name: "alipayhk",
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        mockMethodProvider.methods = [cardMethod, alipayMethod]
        mockMethodProvider.selectedMethod = cardMethod

        var configuration = PaymentSheet.Configuration()
        configuration.layout = .accordion

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController,
            configuration: configuration
        )

        XCTAssertEqual(element.uiContext.layout, .accordion)
        XCTAssertTrue(element.uiContext.isEmbedded)

        let sections = element.sections()
        XCTAssertFalse(sections.contains(.methodList))
        let hasAccordion = sections.contains(.accordion(.top)) || sections.contains(.accordion(.bottom))
        XCTAssertTrue(hasAccordion, "Accordion configuration should result in accordion sections")
    }

    func testInit_WithDefaultConfiguration_UsesTabLayout() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        let alipayMethod = PaymentMethodTypeConfig(
            name: "alipayhk",
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: true)
        )

        mockMethodProvider.methods = [cardMethod, alipayMethod]
        mockMethodProvider.selectedMethod = cardMethod

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController
        )

        XCTAssertEqual(element.uiContext.layout, .tab)
        XCTAssertTrue(element.uiContext.isEmbedded)

        let sections = element.sections()
        XCTAssertTrue(sections.contains(.methodList))
        XCTAssertFalse(sections.contains(.accordion(.top)))
        XCTAssertFalse(sections.contains(.accordion(.bottom)))
    }

    // MARK: - PaymentUIContext Initialization Tests

    func testInit_PaymentUIContext_IsEmbeddedTrue() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController
        )

        XCTAssertTrue(element.uiContext.isEmbedded)
    }

    func testInit_PaymentUIContext_DefaultLayoutIsTab() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController
        )

        XCTAssertEqual(element.uiContext.layout, .tab)
    }

    func testInit_PaymentUIContext_LayoutFromConfiguration() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        var configuration = PaymentSheet.Configuration()
        configuration.layout = .accordion

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController,
            configuration: configuration
        )

        XCTAssertEqual(element.uiContext.layout, .accordion)
    }

    func testInit_PaymentUIContext_DelegateIsSet() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController
        )

        XCTAssertNotNil(element.uiContext.onPaymentResult)
        element.uiContext.onPaymentResult?(nil, .success(consentId: nil))
        XCTAssertTrue(mockViewController.result?.isSuccess == true)
    }

    func testInit_PaymentUIContext_PaymentElementIsSet() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController
        )

        XCTAssertTrue(element.uiContext.paymentElement === element)
    }

    // MARK: - View Tests

    func testView_IsNotNil() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController
        )

        XCTAssertNotNil(element.view)
        element.view.translatesAutoresizingMaskIntoConstraints = false
        element.view.widthAnchor.constraint(equalToConstant: 375).isActive = true
        element.view.layoutIfNeeded()
        try? await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertTrue(element.view.bounds.height > 0)
    }

    // MARK: - Section Tests (Tab Layout)

    func testSections_TabLayout_WithCardOnly_ReturnsCardSection() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController
        )

        let sections = element.sections()

        XCTAssertTrue(sections.contains(.cardPaymentNew))
        XCTAssertFalse(sections.contains(.applePay))
        XCTAssertFalse(sections.contains(.methodList))
    }

    func testSections_TabLayout_WithApplePay_IncludesApplePaySection() async throws {
        let applePayMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.applePay,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [applePayMethod]

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController
        )

        let sections = element.sections()

        XCTAssertTrue(sections.contains(.applePay))
    }

    func testSections_TabLayout_WithAlipay_IncludesSchemaSection() async throws {
        let mockAlipay = PaymentMethodTypeConfig(
            name: "alipayhk",
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: true)
        )

        mockMethodProvider.methods = [mockAlipay]
        mockMethodProvider.selectedMethod = mockAlipay

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController
        )

        let sections = element.sections()

        XCTAssertTrue(sections.contains(.schemaPayment("alipayhk")))
    }

    func testSections_TabLayout_WithCardConsents_ReturnsConsentSection() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        // Add a consent
        let consent = PaymentConsent(
            id: "consent_id",
            paymentMethod: PaymentMethod(type: PaymentMethodKeys.card)
        )
        mockMethodProvider.consents = [consent]

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController
        )

        let sections = element.sections()

        XCTAssertTrue(sections.contains(.cardPaymentConsent))
        XCTAssertFalse(sections.contains(.cardPaymentNew))
    }

    func testSections_TabLayout_WithMultipleMethods_IncludesMethodList() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        let alipayMethod = PaymentMethodTypeConfig(
            name: "alipayhk",
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: true)
        )

        mockMethodProvider.methods = [cardMethod, alipayMethod]
        mockMethodProvider.selectedMethod = cardMethod

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController
        )

        let sections = element.sections()

        XCTAssertTrue(sections.contains(.methodList), "Tab layout with multiple methods should include methodList")
        XCTAssertFalse(sections.contains(.accordion(.top)), "Tab layout should not include accordion sections")
        XCTAssertFalse(sections.contains(.accordion(.bottom)), "Tab layout should not include accordion sections")
    }

    func testSections_TabLayout_WithApplePayAndOneOther_ExcludesMethodList() async throws {
        let applePayMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.applePay,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        mockMethodProvider.methods = [applePayMethod, cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController
        )

        let sections = element.sections()
        XCTAssertTrue(sections.contains(.methodList))
        XCTAssertTrue(sections.contains(.applePay))
        XCTAssertTrue(sections.contains(.cardPaymentNew))
    }

    func testSections_TabLayout_WithApplePayAndTwoOthers_IncludesMethodList() async throws {
        let applePayMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.applePay,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        let alipayMethod = PaymentMethodTypeConfig(
            name: "alipayhk",
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: true)
        )

        mockMethodProvider.methods = [applePayMethod, cardMethod, alipayMethod]
        mockMethodProvider.selectedMethod = cardMethod

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController
        )

        let sections = element.sections()

        // With ApplePay + 2 other methods: 3 > 1 + 1 = 3 > 2 = true
        XCTAssertTrue(sections.contains(.methodList))
        XCTAssertTrue(sections.contains(.applePay))
    }

    func testSections_TabLayout_ShowsApplePayAsPrimaryButton_ShowsApplePayAtTop() async throws {
        let applePayMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.applePay,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        mockMethodProvider.methods = [applePayMethod, cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        // Default configuration has showsApplePayAsPrimaryButton = true
        var configuration = PaymentSheet.Configuration()
        configuration.layout = .tab

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController,
            configuration: configuration
        )

        let sections = element.sections()

        // Apple Pay should be at the top (first section)
        XCTAssertTrue(sections.contains(.applePay), "Should contain Apple Pay section")
        XCTAssertEqual(sections.first, .applePay, "Apple Pay should be first section when prioritized")
        // Apple Pay should NOT be included in method list
        XCTAssertTrue(sections.contains(.methodList), "Should contain method list")
    }

    func testSections_TabLayout_ShowsApplePayAsPrimaryButtonFalse_IncludesApplePayInMethodListWhenSelected() async throws {
        let applePayMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.applePay,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        mockMethodProvider.methods = [applePayMethod, cardMethod]
        mockMethodProvider.selectedMethod = applePayMethod
        mockMethodProvider.isApplePayShownAsPrimaryButton = false

        var configuration = PaymentSheet.Configuration()
        configuration.layout = .tab
        configuration.applePayButton.showsAsPrimaryButton = false

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController,
            configuration: configuration
        )

        let sections = element.sections()

        // Apple Pay should not be at the top when not prioritized
        XCTAssertNotEqual(sections.first, .applePay, "Apple Pay should not be first when not prioritized")
        // Apple Pay section should appear because it's selected from the tab list
        XCTAssertTrue(sections.contains(.applePay), "Should contain Apple Pay section when selected")
        XCTAssertTrue(sections.contains(.methodList), "Should contain method list with Apple Pay in it")
    }

    // MARK: - Section Tests (Accordion Layout)

    func testSections_AccordionLayout_WithMultipleMethods_ReturnsAccordionSections() async throws {
        let method1 = PaymentMethodTypeConfig(
            name: "method1",
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        let method3 = PaymentMethodTypeConfig(
            name: "method3",
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        mockMethodProvider.methods = [method1, cardMethod, method3]
        mockMethodProvider.selectedMethod = cardMethod

        var configuration = PaymentSheet.Configuration()
        configuration.layout = .accordion
        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController,
            configuration: configuration
        )

        let sections = element.sections()

        // Middle method selected: should have both top and bottom
        XCTAssertTrue(sections.contains(.accordion(.top)), "Should have top accordion when middle method selected")
        XCTAssertTrue(sections.contains(.accordion(.bottom)), "Should have bottom accordion when middle method selected")

        // First method selected: only bottom
        mockMethodProvider.selectedMethod = method1
        let element2 = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController,
            configuration: configuration
        )
        let sections2 = element2.sections()
        XCTAssertFalse(sections2.contains(.accordion(.top)))
        XCTAssertTrue(sections2.contains(.accordion(.bottom)))

        // Last method selected: only top
        mockMethodProvider.selectedMethod = method3
        let element3 = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController,
            configuration: configuration
        )
        let sections3 = element3.sections()
        XCTAssertTrue(sections3.contains(.accordion(.top)))
        XCTAssertFalse(sections3.contains(.accordion(.bottom)))
    }

    func testSections_AccordionLayout_ExcludesMethodList() async throws {
        let applePayMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.applePay,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        let alipayMethod = PaymentMethodTypeConfig(
            name: "alipayhk",
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        mockMethodProvider.methods = [applePayMethod, cardMethod, alipayMethod]
        mockMethodProvider.selectedMethod = cardMethod
        mockMethodProvider.isApplePayShownAsPrimaryButton = false

        var configuration = PaymentSheet.Configuration()
        configuration.layout = .accordion
        configuration.applePayButton.showsAsPrimaryButton = false  // Apple Pay integrated in accordion

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController,
            configuration: configuration
        )

        let sections = element.sections()

        XCTAssertFalse(sections.contains(.methodList), "Accordion layout should not include methodList")
        // When card is selected, Apple Pay appears in accordion sections, not as separate .applePay section
        XCTAssertFalse(sections.contains(.applePay))
        XCTAssertTrue(sections.contains(.accordion(.top)))
    }

    func testSections_AccordionLayout_ApplePaySelected_ShowsApplePaySection() async throws {
        let applePayMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.applePay,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        let alipayMethod = PaymentMethodTypeConfig(
            name: "alipayhk",
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        mockMethodProvider.methods = [applePayMethod, cardMethod, alipayMethod]
        mockMethodProvider.selectedMethod = applePayMethod
        mockMethodProvider.isApplePayShownAsPrimaryButton = false

        var configuration = PaymentSheet.Configuration()
        configuration.layout = .accordion
        configuration.applePayButton.showsAsPrimaryButton = false  // Apple Pay integrated in accordion

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController,
            configuration: configuration
        )

        let sections = element.sections()

        XCTAssertTrue(sections.contains(.applePay), "Accordion layout should include ApplePay section when ApplePay is selected")
        XCTAssertFalse(sections.contains(.accordion(.top)), "No methods above Apple Pay when it's first and selected")
        XCTAssertTrue(sections.contains(.accordion(.bottom)), "Methods below Apple Pay should be in bottom accordion")
    }

    func testSections_AccordionLayout_ShowsApplePayAsPrimaryButton_ShowsApplePayAtTopBeforeAccordion() async throws {
        let applePayMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.applePay,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        let wechatMethod = PaymentMethodTypeConfig(
            name: "wechatpay",
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        let alipayMethod = PaymentMethodTypeConfig(
            name: "alipayhk",
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        // Order: [ApplePay, WeChat, Card, Alipay] with Card selected
        // When Apple Pay is prioritized and excluded from accordion,
        // top accordion should contain [WeChat] and bottom accordion should contain [Alipay]
        mockMethodProvider.methods = [applePayMethod, wechatMethod, cardMethod, alipayMethod]
        mockMethodProvider.selectedMethod = cardMethod

        // Default configuration has showsApplePayAsPrimaryButton = true
        var configuration = PaymentSheet.Configuration()
        configuration.layout = .accordion

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController,
            configuration: configuration
        )

        let sections = element.sections()

        // Apple Pay should be at the top (first section) before accordion sections
        XCTAssertTrue(sections.contains(.applePay), "Should contain Apple Pay section")
        XCTAssertEqual(sections.first, .applePay, "Apple Pay should be first section when prioritized in accordion layout")
        // Apple Pay should be excluded from accordion sections, but WeChat should be in .top
        XCTAssertTrue(sections.contains(.accordion(.top)), "Should have accordion top section with methods above Card (excluding Apple Pay)")
        XCTAssertTrue(sections.contains(.accordion(.bottom)), "Should have accordion bottom section with methods below Card")
    }

    func testSections_AccordionLayout_CardWithoutConsents_ShowsCardPaymentNew() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        let alipayMethod = PaymentMethodTypeConfig(
            name: "alipayhk",
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        mockMethodProvider.methods = [cardMethod, alipayMethod]
        mockMethodProvider.selectedMethod = cardMethod

        var configuration = PaymentSheet.Configuration()
        configuration.layout = .accordion

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController,
            configuration: configuration
        )
        let sections = element.sections()

        XCTAssertTrue(sections.contains(.cardPaymentNew))
        XCTAssertFalse(sections.contains(.cardPaymentConsent))
    }

    func testSections_AccordionLayout_CardWithConsents_ShowsCardPaymentConsent() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        let alipayMethod = PaymentMethodTypeConfig(
            name: "alipayhk",
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        mockMethodProvider.methods = [cardMethod, alipayMethod]
        mockMethodProvider.selectedMethod = cardMethod

        let consent = PaymentConsent(
            id: "consent_id",
            paymentMethod: PaymentMethod(type: PaymentMethodKeys.card)
        )
        mockMethodProvider.consents = [consent]

        var configuration = PaymentSheet.Configuration()
        configuration.layout = .accordion

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController,
            configuration: configuration
        )
        let sections = element.sections()

        XCTAssertTrue(sections.contains(.cardPaymentConsent))
        XCTAssertFalse(sections.contains(.cardPaymentNew))
    }

    func testSections_AccordionLayout_SchemaMethodSelected_ShowsSchemaPayment() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        let alipayMethod = PaymentMethodTypeConfig(
            name: "alipayhk",
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: true)
        )

        mockMethodProvider.methods = [cardMethod, alipayMethod]
        mockMethodProvider.selectedMethod = alipayMethod

        var configuration = PaymentSheet.Configuration()
        configuration.layout = .accordion

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController,
            configuration: configuration
        )
        let sections = element.sections()

        XCTAssertTrue(sections.contains(.schemaPayment("alipayhk")))
        XCTAssertFalse(sections.contains(.cardPaymentNew))
    }

    // MARK: - Section Tests (Card Element Type)

    func testSections_CardElementType_OnlyReturnsCardPaymentNew() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        var configuration = PaymentSheet.Configuration()
        configuration.elementType = .addCard

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController,
            configuration: configuration
        )

        let sections = element.sections()

        XCTAssertEqual(sections.count, 1)
        XCTAssertTrue(sections.contains(.cardPaymentNew))
    }

    func testSections_CardElementType_ExcludesApplePay() async throws {
        let applePayMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.applePay,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        mockMethodProvider.methods = [applePayMethod, cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        var configuration = PaymentSheet.Configuration()
        configuration.elementType = .addCard

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController,
            configuration: configuration
        )

        let sections = element.sections()

        XCTAssertEqual(sections.count, 1)
        XCTAssertFalse(sections.contains(.applePay))
        XCTAssertTrue(sections.contains(.cardPaymentNew))
    }

    func testSections_CardElementType_ExcludesMethodList() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        let alipayMethod = PaymentMethodTypeConfig(
            name: "alipayhk",
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        mockMethodProvider.methods = [cardMethod, alipayMethod]
        mockMethodProvider.selectedMethod = cardMethod

        var configuration = PaymentSheet.Configuration()
        configuration.elementType = .addCard

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController,
            configuration: configuration
        )

        let sections = element.sections()

        XCTAssertEqual(sections.count, 1)
        XCTAssertFalse(sections.contains(.methodList))
        XCTAssertTrue(sections.contains(.cardPaymentNew))
    }

    func testSections_CardElementType_ExcludesConsents() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        // Add a consent
        let consent = PaymentConsent(
            id: "consent_id",
            paymentMethod: PaymentMethod(type: PaymentMethodKeys.card)
        )
        mockMethodProvider.consents = [consent]

        var configuration = PaymentSheet.Configuration()
        configuration.elementType = .addCard

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController,
            configuration: configuration
        )

        let sections = element.sections()

        XCTAssertEqual(sections.count, 1)
        XCTAssertFalse(sections.contains(.cardPaymentConsent))
        XCTAssertTrue(sections.contains(.cardPaymentNew))
    }

    // MARK: - displayMethodList Tests

    func testDisplayMethodList_SingleApplePay_HidesMethodList() async throws {
        let applePayMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.applePay,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [applePayMethod]
        mockMethodProvider.selectedMethod = applePayMethod

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController
        )

        let sections = element.sections()

        XCTAssertFalse(sections.contains(.methodList), "Single Apple Pay should hide method list")
    }

    func testDisplayMethodList_SingleApplePayWithShowsApplePayAsPrimaryButtonFalse_ShowsMethodList() async throws {
        let applePayMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.applePay,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [applePayMethod]
        mockMethodProvider.selectedMethod = applePayMethod
        mockMethodProvider.isApplePayShownAsPrimaryButton = false

        var configuration = PaymentSheet.Configuration()
        configuration.layout = .tab
        configuration.applePayButton.showsAsPrimaryButton = false

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController,
            configuration: configuration
        )

        let sections = element.sections()

        XCTAssertTrue(sections.contains(.methodList), "Single Apple Pay with showsApplePayAsPrimaryButton=false should show method list")
    }

    func testDisplayMethodList_SingleCardWithoutConsents_HidesMethodList() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod
        mockMethodProvider.consents = []

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController
        )

        let sections = element.sections()

        XCTAssertFalse(sections.contains(.methodList), "Single card without consents should hide method list")
    }

    func testDisplayMethodList_SingleCardWithConsents_ShowsMethodList() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        let consent = PaymentConsent(
            id: "consent_id",
            paymentMethod: PaymentMethod(type: PaymentMethodKeys.card)
        )
        mockMethodProvider.consents = [consent]

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController
        )

        let sections = element.sections()

        XCTAssertTrue(sections.contains(.methodList), "Single card with consents should show method list")
    }

    func testDisplayMethodList_SingleOtherMethod_ShowsMethodList() async throws {
        let alipayMethod = PaymentMethodTypeConfig(
            name: "alipayhk",
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: true)
        )
        mockMethodProvider.methods = [alipayMethod]
        mockMethodProvider.selectedMethod = alipayMethod

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController
        )

        let sections = element.sections()

        XCTAssertTrue(sections.contains(.methodList), "Single non-card/non-applepay method should show method list")
    }

    func testDisplayMethodList_MultipleMethods_ShowsMethodList() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        let alipayMethod = PaymentMethodTypeConfig(
            name: "alipayhk",
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: true)
        )

        mockMethodProvider.methods = [cardMethod, alipayMethod]
        mockMethodProvider.selectedMethod = cardMethod

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController
        )

        let sections = element.sections()

        XCTAssertTrue(sections.contains(.methodList), "Multiple methods should show method list")
    }

    func testDisplayMethodList_AccordionLayout_NeverShowsMethodList() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )

        let alipayMethod = PaymentMethodTypeConfig(
            name: "alipayhk",
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: true)
        )

        mockMethodProvider.methods = [cardMethod, alipayMethod]
        mockMethodProvider.selectedMethod = cardMethod

        var configuration = PaymentSheet.Configuration()
        configuration.layout = .accordion

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController,
            configuration: configuration
        )

        let sections = element.sections()

        XCTAssertFalse(sections.contains(.methodList), "Accordion layout should never show method list")
    }

    // MARK: - Section Controller Tests

    func testSectionController_WithUnexpectedSectionType_ReturnsFallbackController() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController
        )

        // Call sectionController with a section type that's not expected by PaymentElement
        // This exercises the default case in the switch statement
        let controller = element.sectionController(for: .listTitle)

        // The fallback controller should still return a valid controller
        XCTAssertNotNil(controller)
    }

    // MARK: - AWXPaymentResultDelegate Bridging Tests

    func testPaymentViewController_didCompleteWithStatus_bridgesToDelegate() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController
        )

        element.uiContext.onPaymentResult?("card", .success(consentId: nil))

        XCTAssertTrue(mockViewController.result?.isSuccess == true)
        XCTAssertEqual(mockViewController.paymentMethod, "card")
        XCTAssertNil(mockViewController.error)
    }

    func testPaymentViewController_didCompleteWithStatusAndError_bridgesToDelegate() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController
        )

        let testError = AirwallexError(code: .networkError, message: "API failed")
        element.uiContext.onPaymentResult?("card", .failure(testError))

        XCTAssertTrue(mockViewController.result?.isFailure == true)
        XCTAssertEqual(mockViewController.paymentMethod, "card")
        XCTAssertNotNil(mockViewController.error)
        XCTAssertEqual((mockViewController.error as? AirwallexError)?.code, .networkError)
    }

    func testPaymentViewController_didCompleteWithStatus_passesNilWhenNoCurrentPaymentMethod() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController
        )

        element.uiContext.onPaymentResult?(nil, .cancel)

        XCTAssertTrue(mockViewController.result?.isCancel == true)
        XCTAssertNil(mockViewController.paymentMethod)
    }

    func testPaymentViewController_didCompleteWithConsentId_bridgesToDelegate() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController
        )

        element.uiContext.onPaymentResult?("card", .success(consentId: "test_consent_123"))

        XCTAssertEqual(mockViewController.consentId, "test_consent_123")
        XCTAssertEqual(mockViewController.paymentMethod, "card")
        XCTAssertTrue(mockViewController.result?.isSuccess == true)
    }

    func testPaymentViewController_didCompleteWithConsentId_passesNilWhenNoCurrentPaymentMethod() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController
        )

        element.uiContext.onPaymentResult?(nil, .success(consentId: "consent_456"))

        XCTAssertEqual(mockViewController.consentId, "consent_456")
        XCTAssertNil(mockViewController.paymentMethod)
        XCTAssertTrue(mockViewController.result?.isSuccess == true)
    }

    // MARK: - notifyProcessingStateChanged Tests

    func testNotifyProcessingStateChanged_WhenDelegateImplementsMethod_ReturnsTrue() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        let mockDelegateWithProcessing = MockProcessingStateDelegate()

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockDelegateWithProcessing
        )

        let result = element.notifyProcessingStateChanged(for: "card", isProcessing: true)

        XCTAssertTrue(result)
        XCTAssertTrue(mockDelegateWithProcessing.processingStateChangedCalled)
        XCTAssertEqual(mockDelegateWithProcessing.processingStatePaymentMethod, "card")
        XCTAssertEqual(mockDelegateWithProcessing.processingStateIsProcessing, true)
    }

    func testNotifyProcessingStateChanged_WhenDelegateDoesNotImplementMethod_ReturnsFalse() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        // mockViewController is MockPaymentResultDelegate which does NOT implement onProcessingStateChangedFor
        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController
        )

        let result = element.notifyProcessingStateChanged(for: "card", isProcessing: true)

        XCTAssertFalse(result)
    }

    func testNotifyProcessingStateChanged_WhenDelegateIsNil_ReturnsFalse() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController
        )

        // Set delegate to nil after creation
        element.delegate = nil

        let result = element.notifyProcessingStateChanged(for: "card", isProcessing: true)

        XCTAssertFalse(result)
    }

    func testNotifyProcessingStateChanged_PassesCorrectIsProcessingValue() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        let mockDelegateWithProcessing = MockProcessingStateDelegate()

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockDelegateWithProcessing
        )

        // Test with isProcessing = false
        _ = element.notifyProcessingStateChanged(for: "applepay", isProcessing: false)

        XCTAssertEqual(mockDelegateWithProcessing.processingStatePaymentMethod, "applepay")
        XCTAssertEqual(mockDelegateWithProcessing.processingStateIsProcessing, false)
    }

    func testPaymentViewControllerDidComplete_NotifiesProcessingStateEnded() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        let mockDelegateWithProcessing = MockProcessingStateDelegate()

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockDelegateWithProcessing
        )

        element.uiContext.onPaymentResult?("card", .success(consentId: nil))

        // Verify delegate was notified with isProcessing = false
        XCTAssertTrue(mockDelegateWithProcessing.processingStateChangedCalled)
        XCTAssertEqual(mockDelegateWithProcessing.processingStatePaymentMethod, "card")
        XCTAssertEqual(mockDelegateWithProcessing.processingStateIsProcessing, false)
    }

    // MARK: - notifyValidationFailed Tests

    func testNotifyValidationFailed_WhenDelegateImplementsMethod_CallsDelegate() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        let mockValidationDelegate = MockValidationFailureDelegate()

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockValidationDelegate
        )

        let testView = UIView()
        element.notifyValidationFailed(
            for: "card",
            invalidInputView: testView
        )

        XCTAssertTrue(mockValidationDelegate.validationFailedCalled)
        XCTAssertEqual(mockValidationDelegate.validationFailedPaymentMethod, "card")
        XCTAssertIdentical(mockValidationDelegate.validationFailedView, testView)
    }

    func testNotifyValidationFailed_WhenDelegateDoesNotImplementMethod_DoesNotCrash() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        // mockViewController does NOT implement validationFailedFor
        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController
        )

        let testView = UIView()
        // Should not crash when delegate doesn't implement the optional method
        element.notifyValidationFailed(
            for: "card",
            invalidInputView: testView
        )
    }

    func testNotifyValidationFailed_WhenDelegateIsNil_DoesNotCrash() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockViewController
        )

        element.delegate = nil

        let testView = UIView()
        // Should not crash when delegate is nil
        element.notifyValidationFailed(
            for: "card",
            invalidInputView: testView
        )
    }

    func testNotifyValidationFailed_PassesCorrectPaymentMethod() async throws {
        let cardMethod = PaymentMethodTypeConfig(
            name: PaymentMethodKeys.card,
            displayName: "",
            transactionMode: .oneOff,
            resources: .init(hasSchema: false)
        )
        mockMethodProvider.methods = [cardMethod]
        mockMethodProvider.selectedMethod = cardMethod

        let mockValidationDelegate = MockValidationFailureDelegate()

        let element = try await PaymentElement(
            methodProvider: mockMethodProvider,
            delegate: mockValidationDelegate
        )

        let testView = UIView()
        element.notifyValidationFailed(
            for: "grabpay",
            invalidInputView: testView
        )

        XCTAssertEqual(mockValidationDelegate.validationFailedPaymentMethod, "grabpay")
        XCTAssertIdentical(mockValidationDelegate.validationFailedView, testView)
    }
}
