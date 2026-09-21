//
//  WeChatPayActionProvider.swift
//  AirwallexWeChatPay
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
import Foundation
import WechatOpenSDKDynamic

/// Handles the WeChat Pay `call_sdk` next action.
@MainActor
@objc(AWXWeChatPayActionProvider)
package final class WeChatPayActionProvider: NSObject, ActionProvider {
    /// Test seam for the demo URL mock path.
    var fetchMockURL: (URL) async throws -> Void = { url in
        _ = try await URLSession.shared.data(from: url)
    }
    /// Test seam so unit tests can stub `WXApi.send` without the WeChat app.
    var sendPayRequest: (PayReq) async -> Bool = { request in
        await WXApi.send(request)
    }
    private let context: PaymentContext

    package init(context: PaymentContext) {
        self.context = context
        super.init()
    }

    package func handleNextAction(_ nextAction: AWXConfirmPaymentNextAction) async -> ActionResult {
        let response: WeChatPaySDKResponse
        do {
            response = try WeChatPaySDKResponse(payload: nextAction.payload)
        } catch {
            return .failure(error)
        }
        if let url = response.mockURL {
            return await mockWeChatPayment(url: url)
        }
        return await payWithWeChatSDK(response)
    }

    private func mockWeChatPayment(url: URL) async -> ActionResult {
        do {
            try await fetchMockURL(url)
            return .success(paymentConsentId: nil)
        } catch {
            return .failure(error)
        }
    }

    private func payWithWeChatSDK(_ response: WeChatPaySDKResponse) async -> ActionResult {
        WXApi.registerApp(response.appId ?? "", universalLink: context.session.returnURL ?? "")
        let request = PayReq()
        request.partnerId = response.partnerId
        request.prepayId = response.prepayId
        request.package = response.package
        request.nonceStr = response.nonceStr
        request.timeStamp = response.timeStamp
        request.sign = response.sign

        let success = await sendPayRequest(request)
        guard success else {
            if !request.description.isEmpty {
                AnalyticsLogger.shared().logError(withName: "wechat_redirect", additionalInfo: ["message": request.description])
            }
            return .failure(
                NSError(
                    domain: AWXSDKErrorDomain,
                    code: AWXSDKErrorCode.internalError.rawValue,
                    userInfo: [NSLocalizedDescriptionKey: "Failed to request WeChat service."]
                )
            )
        }
        AnalyticsLogger.shared().logPageView(withName: "wechat_redirect")
        return .inProgress
    }
}
