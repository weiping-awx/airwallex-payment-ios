//
//  SessionLanguageTests.swift
//  AirwallexPaymentTests
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexPayment
import XCTest

final class SessionLanguageTests: XCTestCase {
    private var mockPaymentIntent: AWXPaymentIntent!

    override func setUpWithError() throws {
        try super.setUpWithError()
        mockPaymentIntent = AWXPaymentIntent()
        mockPaymentIntent.id = "intent_id"
        mockPaymentIntent.currency = "AUD"
        mockPaymentIntent.amount = NSDecimalNumber(value: 100)
    }

    func testLanguageResolverNegotiatesSupportedRegionalAndScriptValues() {
        XCTAssertEqual(resolvePaymentLanguage("ja"), .japanese)
        XCTAssertEqual(resolvePaymentLanguage("ja-JP"), .japanese)
        XCTAssertEqual(resolvePaymentLanguage("pt-BR"), .portugueseBrazil)
        XCTAssertEqual(resolvePaymentLanguage("zh-Hant-TW"), .chineseTraditional)
    }

    func testLanguageResolverTrimsWithoutMutatingRawSessionLang() {
        let session = Session(
            paymentIntent: mockPaymentIntent,
            countryCode: "AU",
            lang: "  ja-JP \n"
        )

        XCTAssertEqual(session.resolvedPaymentLanguage, .japanese)
        XCTAssertEqual(session.lang, "  ja-JP \n")
    }

    func testLanguageResolverUsesAppPreferenceForNilOrEmptyAndEnglishForUnsupported() {
        let expected = Bundle.preferredLocalizations(
            from: Bundle.payment.localizations,
            forPreferences: Bundle.main.preferredLocalizations
        ).first.flatMap(AWXPaymentLanguage.init(rawValue:)) ?? .english

        XCTAssertEqual(resolvePaymentLanguage(nil), expected)
        XCTAssertEqual(resolvePaymentLanguage(""), expected)
        XCTAssertEqual(resolvePaymentLanguage(" \n "), expected)
        XCTAssertEqual(resolvePaymentLanguage("not-a-supported-language"), .english)
    }
}
