//
//  RiskLogger.swift
//  AirwallexCore
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexRisk)
import AirwallexRisk
#endif
import Foundation

extension SDKMode {
    var riskEnvironment: AirwallexRiskEnvironment {
        switch self {
        case .staging:
            return .staging
        case .production:
            return .production
        case .preview:
            return .preview
        }
    }
}

package enum RiskLauncher {
    private static var didStart = false

    static func startIfNeeded(mode: SDKMode, clientSecret: String?) {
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
        payload(from: clientSecret)?["account_id"] as? String
    }

    static func businessName(from clientSecret: String?) -> String? {
        payload(from: clientSecret)?["business_name"] as? String
    }

    private static func payload(from clientSecret: String?) -> [String: Any]? {
        guard let clientSecret else { return nil }
        let segments = clientSecret.components(separatedBy: ".")
        guard segments.count > 1 else { return nil }
        guard let data = Data(base64NoPadding: segments[1]),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        return json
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

package enum RiskEvent: String {
    package enum Page: String {
        case consent = "page_consent"
        case createCard = "page_create_card"
        case applePay = "page_apple_pay"
    }

    case showApplePay = "show_apple_pay"
    case showCreateCard = "show_create_card"
    case showConsent = "show_consent"

    case inputCardNumber = "input_card_number"
    case inputCardExpiry = "input_card_expiry"
    case inputCardCVC = "input_card_cvc"
    case inputCardHolderName = "input_card_holder_name"
    case clickPaymentButton = "click_payment_button"
}

package enum RiskLogger {
    package static func log(_ event: RiskEvent, screen: RiskEvent.Page?) {
        guard !ProcessInfo.isRunningUnitTest else { return }
        Risk.log(event: event.rawValue, screen: screen?.rawValue)
    }

    package static func log(_ event: Risk.Events, screen: RiskEvent.Page? = nil) {
        guard !ProcessInfo.isRunningUnitTest else { return }
        Risk.log(event: event, screen: screen?.rawValue)
    }
}

extension ProcessInfo {
    static var isRunningUnitTest: Bool {
        processInfo.environment["XCTestConfigurationFilePath"] != nil
    }
}

private extension Data {
    init?(base64NoPadding string: String) {
        var encoded = string
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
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
