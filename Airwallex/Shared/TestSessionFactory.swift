//
//  TestSessionFactory.swift
//  Airwallex
//
//  Created by Weiping Li on 2026/9/10.
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirwallexCore
@testable import AirwallexPayment
import Foundation

enum TestSessionFactory {
    static func paymentIntent(
        id: String = "int_test",
        amount: NSDecimalNumber = 1,
        currency: String = "AUD",
        customerId: String? = "cus_test",
        clientSecret: String = "client_secret"
    ) -> AWXPaymentIntent {
        let intent = AWXPaymentIntent()
        intent.id = id
        intent.amount = amount
        intent.currency = currency
        intent.customerId = customerId
        intent.clientSecret = clientSecret
        return intent
    }

    static func session(
        paymentIntent: AWXPaymentIntent? = nil,
        countryCode: String = "AU",
        applePayOptions: AWXApplePayOptions? = nil,
        autoCapture: Bool = true,
        autoSaveCardForFuturePayments: Bool = true,
        billing: AWXPlaceDetails? = nil,
        hidePaymentConsents: Bool = false,
        lang: String? = nil,
        paymentMethods: [String]? = nil,
        paymentConsentOptions: PaymentConsentOptions? = nil,
        requiredBillingContactFields: RequiredBillingContactFields = .name,
        returnURL: String? = nil
    ) -> Session {
        Session(
            paymentIntent: paymentIntent ?? Self.paymentIntent(),
            countryCode: countryCode,
            applePayOptions: applePayOptions,
            autoCapture: autoCapture,
            autoSaveCardForFuturePayments: autoSaveCardForFuturePayments,
            billing: billing,
            hidePaymentConsents: hidePaymentConsents,
            lang: lang,
            paymentMethods: paymentMethods,
            paymentConsentOptions: paymentConsentOptions,
            requiredBillingContactFields: requiredBillingContactFields,
            returnURL: returnURL
        )
    }

    static func recurringSession(
        amount: NSDecimalNumber = 0,
        countryCode: String = "AU",
        nextTriggeredBy: AirwallexNextTriggerByType = .customerType,
        merchantTriggerReason: AirwallexMerchantTriggerReason = .undefined
    ) -> Session {
        session(
            paymentIntent: paymentIntent(amount: amount),
            countryCode: countryCode,
            paymentConsentOptions: PaymentConsentOptions(
                nextTriggeredBy: nextTriggeredBy,
                merchantTriggerReason: merchantTriggerReason
            )
        )
    }
}

/// Protocol double for cases that must not be a `Session`.
final class FakeAWXSession: NSObject, AWXSession {
    var countryCode: String = "AU"
    var lang: String?
    var billing: AWXPlaceDetails?
    var requiredBillingContactFields: RequiredBillingContactFields = .name
    var applePayOptions: AWXApplePayOptions?
    var paymentMethods: [String]?
    var returnURL: String?
    var hidePaymentConsents = false
    var paymentIntent: AWXPaymentIntent?
    var autoCapture = true
    var nextTriggerByType: AirwallexNextTriggerByType = .customerType
    var merchantTriggerReason: AirwallexMerchantTriggerReason = .undefined

    var transactionMode: String { AWXPaymentTransactionModeOneOff }
    var customerId: String? { paymentIntent?.customerId }
    var currency: String { paymentIntent?.currency ?? "AUD" }
    var amount: NSDecimalNumber { paymentIntent?.amount ?? 1 }
    var paymentIntentId: String? { paymentIntent?.id }
    func updateInitialPaymentIntentId(_ initialPaymentIntentId: String) {}
}
