//
//  ActionProviderFactory.swift
//  AirwallexPayment
//
//  Created by Weiping Li on 15/9/26.
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
#if canImport(AirwallexCoreSwift)
import AirwallexCoreSwift
#endif
import UIKit

package enum ActionProviderFactory {
    @MainActor
    package static func make(for nextAction: AWXConfirmPaymentNextAction, context: PaymentContext) -> any ActionProvider {
        switch NextActionType(rawValue: nextAction.type) {
        case .redirectIframe:
            return ThreeDSActionProvider(context: context)
        case .redirect:
            return RedirectActionProvider(context: context)
        case .callSDK:
            guard let providerType = loadWeChatPayActionProviderClass() else {
                return UnknownActionProvider(context: context)
            }
            return providerType.init(context: context)
        case .none:
            return UnknownActionProvider(context: context)
        }
    }
}

private enum NextActionType: String {
    case redirectIframe = "redirect_iframe"
    case redirect
    case callSDK = "call_sdk"
}

/// Loads `WeChatPayActionProvider` without importing `AirwallexWeChatPay`.
func loadWeChatPayActionProviderClass() -> (NSObject & ActionProvider).Type? {
    [
        "AirwallexWeChatPay.WeChatPayActionProvider",
        "AirwallexWeChatPay.AWXWeChatPayActionProvider",
        "AWXWeChatPayActionProvider"
    ]
    .compactMap { NSClassFromString($0) as? (NSObject & ActionProvider).Type }
    .first
}
