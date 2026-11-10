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
        status: PaymentIntent.Status = .requiresPaymentMethod,
        amount: NSDecimalNumber = 1,
        currency: String = "AUD",
        customerId: String? = "cus_test",
        clientSecret: String = "client_secret"
    ) -> PaymentIntent {
        PaymentIntent(
            id: id,
            status: status,
            amount: amount.decimalValue,
            currency: currency,
            customerId: customerId,
            clientSecret: clientSecret
        )
    }

    static func paymentIntent(json: [String: Any]) throws -> PaymentIntent {
        var payload = json
        if payload["id"] == nil {
            payload["id"] = "int_test"
        }
        if payload["status"] == nil {
            payload["status"] = "SUCCEEDED"
        }
        let data = try JSONSerialization.data(withJSONObject: payload)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(PaymentIntent.self, from: data)
    }

    static func session(
        paymentIntent: PaymentIntent? = nil,
        countryCode: String = "AU",
        applePayOptions: ApplePayOptions? = nil,
        autoCapture: Bool = true,
        billing: ContactInfo? = nil,
        lang: String? = nil,
        paymentConsentOptions: PaymentConsentOptions? = nil,
        returnURL: String? = nil
    ) -> Session {
        Session(
            paymentIntent: paymentIntent ?? Self.paymentIntent(),
            countryCode: countryCode,
            applePayOptions: applePayOptions,
            autoCapture: autoCapture,
            billing: billing,
            lang: lang,
            paymentConsentOptions: paymentConsentOptions,
            returnURL: returnURL
        )
    }

    static func recurringSession(
        amount: NSDecimalNumber = 0,
        countryCode: String = "AU",
        applePayOptions: ApplePayOptions? = nil,
        nextTriggeredBy: NextTriggerBy = .customer,
        merchantTriggerReason: MerchantTriggerReason = .undefined
    ) -> Session {
        session(
            paymentIntent: paymentIntent(amount: amount),
            countryCode: countryCode,
            applePayOptions: applePayOptions,
            paymentConsentOptions: PaymentConsentOptions(
                nextTriggeredBy: nextTriggeredBy,
                merchantTriggerReason: merchantTriggerReason
            )
        )
    }
}

extension PaymentIntent {
    func with(
        id: String? = nil,
        status: Status? = nil,
        amount: Decimal? = nil,
        currency: String? = nil,
        customerId: String? = nil,
        clientSecret: String? = nil,
        clearCustomerId: Bool = false
    ) -> PaymentIntent {
        PaymentIntent(
            id: id ?? self.id,
            status: status ?? self.status,
            nextAction: nextAction,
            latestPaymentAttempt: latestPaymentAttempt,
            amount: amount ?? self.amount,
            currency: currency ?? self.currency,
            customerId: clearCustomerId ? nil : (customerId ?? self.customerId),
            clientSecret: clientSecret ?? self.clientSecret,
            paymentConsentId: paymentConsentId
        )
    }
}
