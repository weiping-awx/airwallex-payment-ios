//
//  Risk.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
@preconcurrency import AirwallexCore
#endif
#if canImport(AirwallexRisk)
import AirwallexRisk
#endif
import Foundation

extension AirwallexSDKMode {
    var riskEnvironment: AirwallexRiskEnvironment {
        switch self {
        case .demoMode:
            return .demo
        case .stagingMode:
            return .staging
        case .productionMode:
            return .production
        case .previewMode:
            return .preview
        }
    }
}

package enum RiskLauncher {
    private static var didStart = false

    static func startIfNeeded(mode: AirwallexSDKMode, clientSecret: String?) {
        guard !didStart else { return }
        didStart = true
        Risk.start(
            accountID: ClientSecret.accountID(from: clientSecret),
            with: AirwallexRiskConfiguration(
                environment: mode.riskEnvironment,
                tenant: .pa,
                bufferTimeInterval: 5
            )
        )
    }
}

package enum ClientSecret {
    static func accountID(from clientSecret: String?) -> String? {
        guard let clientSecret else { return nil }
        let segments = clientSecret.components(separatedBy: ".")
        guard segments.count > 1 else { return nil }
        guard let data = Data(base64NoPadding: segments[1]),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        return json["account_id"] as? String
    }

    static func update(_ clientSecret: String?) {
        // TODO: Checkout sessions are org-level. The checkout token payload has org_id,
        // not account_id. AirwallexRisk and AirTracker still take an account id, so do
        // not bind them from checkoutToken until those SDKs support org-level identity.
        let accountID = accountID(from: clientSecret)
        Risk.set(accountID: accountID)
        AnalyticsLogger.shared.setAccountID(accountID)
    }
}

private extension Data {
    init?(base64NoPadding string: String) {
        var encoded = string
        let remainder = encoded.count % 4
        if remainder > 0 {
            encoded += String(repeating: "=", count: 4 - remainder)
        }
        guard !encoded.isEmpty, let data = Data(base64Encoded: encoded) else {
            return nil
        }
        self = data
    }
}
