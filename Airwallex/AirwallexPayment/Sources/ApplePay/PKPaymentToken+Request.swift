//
//  PKPaymentToken+Request.swift
//  AirwallexPayment
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCoreSwift)
import AirwallexCoreSwift
#endif
import Foundation
import PassKit

extension PKPaymentToken {
    /// Apple Pay token payload sent with a confirm request.
    /// - Parameter billingPayload: Billing fields from `PKContact.payloadForRequest()`.
    func payloadForRequest(withBilling billingPayload: [String: Any]?) throws -> [String: Any] {
        let paymentData = Self.paymentDataForRequest(paymentData, environment: ProcessInfo.processInfo.environment)
        let paymentJSON = try Self.paymentJSONObject(from: paymentData)
        let header = paymentJSON["header"] as? [String: Any] ?? [:]

        var payload: [String: Any] = [:]
        if let billingPayload {
            payload["billing"] = billingPayload
        }
        payload["card_brand"] = paymentMethod.network?.rawValue.lowercased() ?? ""
        payload["card_type"] = paymentMethod.typeNameForRequest()
        Self.set(paymentJSON["data"], for: "data", on: &payload)
        Self.set(header["ephemeralPublicKey"], for: "ephemeral_public_key", on: &payload)
        Self.set(header["publicKeyHash"], for: "public_key_hash", on: &payload)
        Self.set(header["transactionId"], for: "transaction_id", on: &payload)
        Self.set(paymentJSON["signature"], for: "signature", on: &payload)
        Self.set(paymentJSON["version"], for: "version", on: &payload)
        return payload
    }

    static func paymentDataForRequest(_ paymentData: Data, environment: [String: String]) -> Data {
        if environment["IS_UI_TESTING"] == "1",
           let mockToken = environment["UI_TESTING_MOCK_APPLEPAY_TOKEN"],
           !mockToken.isEmpty {
            return Data(mockToken.utf8)
        }
        return paymentData
    }

    private static func paymentJSONObject(from paymentData: Data) throws -> [String: Any] {
        let jsonObject = try JSONSerialization.jsonObject(with: paymentData, options: [])
        guard let paymentJSON = jsonObject as? [String: Any] else {
            throw NSError(
                domain: NSCocoaErrorDomain,
                code: CocoaError.coderReadCorrupt.rawValue,
                userInfo: [NSLocalizedDescriptionKey: "Apple Pay payment data is not a JSON object."]
            )
        }
        return paymentJSON
    }

    private static func set(_ value: Any?, for key: String, on payload: inout [String: Any]) {
        guard let value else {
            AnalyticsLogger.log(
                errorName: "apple_pay_token",
                errorMessage: "Missing \(key) in Apple Pay token"
            )
            return
        }
        payload[key] = value
    }
}
