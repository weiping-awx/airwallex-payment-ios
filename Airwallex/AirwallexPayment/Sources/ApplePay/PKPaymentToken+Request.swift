//
//  PKPaymentToken+Request.swift
//  AirwallexPayment
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
import Foundation
import PassKit

/// https://developer.apple.com/documentation/passkit/payment-token-format-reference
private struct ApplePayPaymentData: Decodable {
    struct Header: Decodable {
        let ephemeralPublicKey: String
        let publicKeyHash: String
        let transactionId: String
    }

    let data: String
    let header: Header
    let signature: String
    let version: String
}

extension PKPaymentToken {
    /// Apple Pay token payload sent with a confirm request.
    /// - Parameter billingPayload: Billing fields from `PKContact.payloadForRequest()`.
    func payloadForRequest(withBilling billingPayload: [String: Any]?) throws(AirwallexError) -> [String: Any] {
        let rawData = Self.paymentDataForRequest(paymentData, environment: ProcessInfo.processInfo.environment)
        let tokenData = try Self.decodePaymentData(from: rawData)

        var payload: [String: Any] = [
            "card_brand": paymentMethod.network?.rawValue.lowercased() ?? "",
            "card_type": paymentMethod.typeNameForRequest(),
            "data": tokenData.data,
            "ephemeral_public_key": tokenData.header.ephemeralPublicKey,
            "public_key_hash": tokenData.header.publicKeyHash,
            "transaction_id": tokenData.header.transactionId,
            "signature": tokenData.signature,
            "version": tokenData.version
        ]
        if let billingPayload {
            payload["billing"] = billingPayload
        }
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

    private static func decodePaymentData(from paymentData: Data) throws(AirwallexError) -> ApplePayPaymentData {
        do {
            return try JSONDecoder().decode(ApplePayPaymentData.self, from: paymentData)
        } catch {
            throw AirwallexError(
                code: .applePayTokenInvalid,
                message: error.localizedDescription,
                underlyingError: error
            )
        }
    }
}
