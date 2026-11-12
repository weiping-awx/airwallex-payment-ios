//
//  AccordionPaymentSectionControllerTests.swift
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
