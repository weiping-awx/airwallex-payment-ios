//
//  PaymentConsentOptions.swift
//  Airwallex
//
//  Created by Weiping Li on 2025/8/18.
//  Copyright © 2025 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
import Foundation

/// The associated Payment Consent to set up along with the Payment Intent.
public final class PaymentConsentOptions: NSObject {
    /// The party to trigger subsequent payments. One of `merchant`, `customer`.
    public let nextTriggeredBy: NextTriggerBy

    /// Indicate whether the subsequent payments are scheduled.
    /// Only applicable when `next_triggered_by` is `merchant`. One of `.undefined`, `scheduled`, `unscheduled`, `installments`. Default: `.undefined`
    /// Note: Automatically set to `.undefined` when `nextTriggeredBy` is `.customer`
    public let merchantTriggerReason: MerchantTriggerReason

    /// Terms to specify how this Payment Consent will be used.
    /// Optional.
    public let termsOfUse: TermsOfUse?
    
    /// Creates a new payment consent options instance for recurring payments.
    ///
    /// - Parameters:
    ///   - nextTriggeredBy: Specifies which party will trigger subsequent payments.
    ///                      Use `.merchant` when merchant initiates future payments,
    ///                      or `.customer` when customer initiates future payments.
    ///   - merchantTriggerReason: Indicates whether subsequent payments are scheduled.
    ///                           Only applicable when nextTriggeredBy is `.merchant`.
    ///                           Default value is `.undefined`.
    ///   - termsOfUse: Terms to specify how this Payment Consent will be used.
    public init(nextTriggeredBy: NextTriggerBy,
                merchantTriggerReason: MerchantTriggerReason = .undefined,
                termsOfUse: TermsOfUse? = nil) {
        self.nextTriggeredBy = nextTriggeredBy
        self.merchantTriggerReason = nextTriggeredBy == .customer ? .undefined : merchantTriggerReason
        self.termsOfUse = termsOfUse
    }
    
    package func validate() throws {
        switch nextTriggeredBy {
        case .customer:
            guard merchantTriggerReason == .undefined else {
                throw NSError(
                    domain: AWXSDKErrorDomain,
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: "merchant trigger reason should be .undefined for CIT recurring options"]
                )
            }
        case .merchant, .unknown:
            break
        }
    }
}

extension PaymentConsentOptions: Encodable {
    enum CodingKeys: String, CodingKey {
        case nextTriggeredBy
        case merchantTriggerReason
        case termsOfUse
    }
    
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(nextTriggeredBy, forKey: .nextTriggeredBy)
        if nextTriggeredBy == .merchant, merchantTriggerReason != .undefined {
            try container.encode(merchantTriggerReason, forKey: .merchantTriggerReason)
        }
        try container.encodeIfPresent(termsOfUse, forKey: .termsOfUse)
    }
}

extension PaymentConsentOptions: AWXJSONEncodable {
    public func encodeToJSON() -> [AnyHashable: Any] {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        do {
            let data = try encoder.encode(self)
            let jsonObject = try JSONSerialization.jsonObject(with: data)
            guard let jsonObject = jsonObject as? [AnyHashable: Any] else {
                throw NSError(
                    domain: AWXSDKErrorDomain,
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: "encoded json object can not be casted to [AnyHashable : Any]"]
                )
            }
            return jsonObject
        } catch {
            SDKLogger.error(error.localizedDescription)
            assert(false, error.localizedDescription)
            return [:]
        }
    }
}
