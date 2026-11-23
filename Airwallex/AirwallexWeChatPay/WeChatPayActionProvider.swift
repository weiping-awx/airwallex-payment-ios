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

    package func handleNextAction(_ nextAction: NextAction) async -> PaymentResult {
        let response: WeChatPaySDKResponse
        do {
            response = try WeChatPaySDKResponse(payload: nextAction.data)
        } catch {
            return .failure(
                AirwallexError(
                    code: .weChatPayFailed,
                    message: error.localizedDescription,
                    underlyingError: error
                )
            )
        }
        if let url = response.mockURL {
            return await mockWeChatPayment(url: url)
        }
        return await payWithWeChatSDK(response)
    }

    private func mockWeChatPayment(url: URL) async -> PaymentResult {
        do {
            try await fetchMockURL(url)
            return .success(consentId: nil)
        } catch {
            return .failure(
                AirwallexError(
                    code: .weChatPayFailed,
                    message: error.localizedDescription,
                    additionalInfo: [.url: url.absoluteString],
                    underlyingError: error
                )
            )
        }
    }

    private func payWithWeChatSDK(_ response: WeChatPaySDKResponse) async -> PaymentResult {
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
            return .failure(
                AirwallexError(
                    code: .weChatPayFailed,
                    message: "Failed to request WeChat service."
                )
            )
        }
        context.analytics.log(pageView: .wechatRedirect)
        return .inProgress
    }
}
