//
//  AccordionPaymentSectionControllerTests.swift
//  AirwallexPaymentSheetTests
//
//  Created by Weiping Li on 2025/4/14.
//  Copyright © 2025 Airwallex. All rights reserved.
//

@testable import AirwallexCore
@testable import AirwallexPaymentSheet
import Testing
import UIKit
import XCTest

class AccordionPaymentSectionControllerTests: BasePaymentSectionControllerTests {
    
    private let mockMethodNames = [ "axs_kiosk", "alipaycn", PaymentMethodKeys.card, "atome", "wechatpay"]
    
    override func setUp() {
        super.setUp()
        mockSectionProvider.layout = .accordion
        let data = Bundle.dataOfFile("method_types")!
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let methodTypesResponse = try! decoder.decode(PagedResponse<PaymentMethodTypeConfig>.self, from: data)
        var methodTypes = [PaymentMethodTypeConfig]()
        for name in mockMethodNames {
            if let methodType = methodTypesResponse.items.first(where: { $0.name == name }) {
                methodTypes.append(methodType)
            }
        }
        mockMethodProvider.methods = methodTypes
    }
    
    func testMethodsForAccordionPosition() {
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()
        guard let sectionController = mockManager.sectionControllers[PaymentSectionType.accordion(.top)] else {
            XCTFail()
            return
        }
        XCTAssertNil(mockManager.sectionControllers[PaymentSectionType.accordion(.bottom)])
        XCTAssertEqual(sectionController.items, mockMethodNames)
    }
    
    func testMethodsForAccordionPosition_withSelectedMethod() {
        mockMethodProvider.selectedMethod = mockMethodProvider.method(named: PaymentMethodKeys.card)
        mockManager.performUpdates()
        mockViewController.view.layoutIfNeeded()
        guard let accordionTop = mockManager.sectionControllers[PaymentSectionType.accordion(.top)] else {
            XCTFail()
            return
        }
        guard let accordionBot = mockManager.sectionControllers[PaymentSectionType.accordion(.bottom)] else {
            XCTFail()
            return
        }
        
        let index = mockMethodNames.firstIndex(of: PaymentMethodKeys.card)!
        XCTAssertEqual(accordionTop.items, Array(mockMethodNames[..<index]))
        XCTAssertEqual(accordionBot.items, Array(mockMethodNames[(index+1)...]))
    }
    
    func testHandleUserSelection() {
        mockManager.performUpdates()
        XCTAssertEqual(mockManager.sections, [PaymentSectionType.accordion(.top)])
        guard let accordionTop = mockManager.sectionControllers[PaymentSectionType.accordion(.top)] else {
            XCTFail()
            return
        }
        accordionTop.collectionView(didSelectItem: accordionTop.sectionItem(PaymentMethodKeys.card), at: IndexPath())
        mockManager.performUpdates()
        XCTAssertEqual(mockManager.sections, [PaymentSectionType.accordion(.top), PaymentSectionType.cardPaymentNew, PaymentSectionType.accordion(.bottom)])
    }
}

@MainActor
@Suite
struct AccordionCardSchemesTests {

    @Test func checkoutSessionPrefersMerchantNetworksAndIncludesMaestro() throws {
        let cardMethod = makeMethod(name: PaymentMethodKeys.card, cardSchemes: [.amex])
        let lpmMethod = makeMethod(name: "alipaycn")
        let harness = makeHarness(
            methods: [lpmMethod, cardMethod],
            selectedMethod: lpmMethod,
            session: makeCheckoutSession(
                networks: [.visa, .mastercard, .visa, CardBrand(rawValue: "unknown")],
                methods: [lpmMethod, cardMethod]
            )
        )

        let cardCell = try #require(harness.cell(for: PaymentMethodKeys.card, in: .bottom) as? AccordionCardMethodCell)
        #expect(cardCell.viewModel?.cardBrands == [.visa, .mastercard, .maestro])
        #expect(cardCell.cardBrandView.viewModel?.cardBrands == [.visa, .mastercard, .maestro])
    }

    @Test func checkoutSessionFallsBackToCardMethodSchemesWhenNetworksEmpty() throws {
        let cardMethod = makeMethod(name: PaymentMethodKeys.card, cardSchemes: [.visa, .amex])
        let lpmMethod = makeMethod(name: "alipaycn")
        let harness = makeHarness(
            methods: [lpmMethod, cardMethod],
            selectedMethod: lpmMethod,
            session: makeCheckoutSession(
                networks: [],
                methods: [lpmMethod, cardMethod]
            )
        )

        let cardCell = try #require(harness.cell(for: PaymentMethodKeys.card, in: .bottom) as? AccordionCardMethodCell)
        #expect(cardCell.viewModel?.cardBrands == [.visa, .amex])
    }

    @Test func nonCheckoutSessionUsesCardMethodSchemesWithMaestroWhenMastercardSupported() throws {
        let cardMethod = makeMethod(name: PaymentMethodKeys.card, cardSchemes: [.visa, .mastercard])
        let lpmMethod = makeMethod(name: "alipaycn")
        let harness = makeHarness(
            methods: [lpmMethod, cardMethod],
            selectedMethod: lpmMethod
        )

        let cardCell = try #require(harness.cell(for: PaymentMethodKeys.card, in: .bottom) as? AccordionCardMethodCell)
        #expect(cardCell.viewModel?.cardBrands == [.visa, .mastercard, .maestro])
    }

    @Test func nonCheckoutSessionOmitsMaestroWithoutMastercard() throws {
        let cardMethod = makeMethod(name: PaymentMethodKeys.card, cardSchemes: [.visa, .amex])
        let lpmMethod = makeMethod(name: "alipaycn")
        let harness = makeHarness(
            methods: [lpmMethod, cardMethod],
            selectedMethod: lpmMethod
        )

        let cardCell = try #require(harness.cell(for: PaymentMethodKeys.card, in: .bottom) as? AccordionCardMethodCell)
        #expect(cardCell.viewModel?.cardBrands == [.visa, .amex])
    }

    @Test func nonCardMethodHasEmptyCardBrands() throws {
        let cardMethod = makeMethod(name: PaymentMethodKeys.card, cardSchemes: [.visa, .mastercard])
        let lpmMethod = makeMethod(name: "alipaycn")
        let harness = makeHarness(
            methods: [lpmMethod, cardMethod],
            selectedMethod: cardMethod,
            session: makeCheckoutSession(
                networks: [.visa, .mastercard],
                methods: [lpmMethod, cardMethod]
            )
        )

        let lpmCell = try #require(harness.cell(for: "alipaycn", in: .top) as? AccordionPaymentMethodCell)
        #expect(lpmCell.viewModel?.cardBrands.isEmpty == true)
    }

    @MainActor
    private struct Harness {
        let viewController: MockPaymentResultDelegate
        let methodProvider: MockMethodProvider
        let sectionProvider: MockPaymentSectionProvider
        let manager: CollectionViewManager<PaymentSectionType, String, MockPaymentSectionProvider>

        func cell(for methodName: String, in position: AccordionSectionController.Position) -> UICollectionViewCell? {
            guard let sectionController = manager.sectionControllers[.accordion(position)] else {
                return nil
            }
            return sectionController.context.cellForItem(sectionController.sectionItem(methodName))
        }
    }

    private func makeHarness(
        methods: [PaymentMethodTypeConfig],
        selectedMethod: PaymentMethodTypeConfig?,
        session: Session? = nil
    ) -> Harness {
        let viewController = MockPaymentResultDelegate()
        let methodProvider = MockMethodProvider(methods: methods, consents: [])
        if let session {
            methodProvider.session = session
        }
        methodProvider.selectedMethod = selectedMethod
        let sectionProvider = MockPaymentSectionProvider(methodProvider: methodProvider)
        sectionProvider.layout = .accordion
        let manager = CollectionViewManager(sectionProvider: sectionProvider)
        let collectionView = manager.collectionView
        collectionView?.frame = viewController.view.bounds
        viewController.view.addSubview(manager.collectionView)
        collectionView?.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        manager.performUpdates()
        viewController.view.layoutIfNeeded()
        return Harness(
            viewController: viewController,
            methodProvider: methodProvider,
            sectionProvider: sectionProvider,
            manager: manager
        )
    }

    private func makeMethod(
        name: String,
        cardSchemes: [CardBrand]? = nil
    ) -> PaymentMethodTypeConfig {
        PaymentMethodTypeConfig(
            name: name,
            displayName: name.capitalized,
            transactionMode: .oneOff,
            cardSchemes: cardSchemes,
            resources: .init()
        )
    }

    private func makeCheckoutSession(
        networks: [CardBrand]?,
        methods: [PaymentMethodTypeConfig]
    ) -> Session {
        let response = CheckoutSessionResponse(
            sellerId: "seller",
            mode: .payment,
            status: .requested,
            expiresAt: "2026-10-26T00:00:00Z",
            configuration: .init(
                paymentOptions: .init(supportedCardNetworks: networks)
            ),
            dataCollection: .init(),
            currency: "AUD",
            clientSecret: "secret",
            customerId: "cus_checkout",
            availablePaymentMethods: methods
        )
        let session = Session(checkoutToken: "checkout-token")
        session.apply(response)
        return session
    }
}
