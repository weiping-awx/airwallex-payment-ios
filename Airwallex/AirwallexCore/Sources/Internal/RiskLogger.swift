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
            accountID: JWTDecoder.accountID(from: clientSecret),
            with: AirwallexRiskConfiguration(
                environment: mode.riskEnvironment,
                tenant: .pa,
                bufferTimeInterval: 5
            )
        )
    }

    static func setAccountID(_ accountID: String?) {
        Risk.set(accountID: accountID)
    }
}

package enum JWTDecoder {
    static func accountID(from token: String?) -> String? {
        payload(from: token)?["account_id"] as? String
    }

    static func businessName(from token: String?) -> String? {
        payload(from: token)?["business_name"] as? String
    }

    static func checkoutSessionId(from token: String?) -> String? {
        guard let resourceId = payload(from: token)?["resource_id"] as? String else {
            return nil
        }
        let raw = resourceId.split(separator: ":", omittingEmptySubsequences: false).last.map(String.init) ?? resourceId
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func payload(from token: String?) -> [String: Any]? {
        guard let token else { return nil }
        let segments = token.components(separatedBy: ".")
        guard segments.count > 1 else { return nil }
        guard let data = Data(base64NoPadding: segments[1]),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        return json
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
