//
//  AnalyticsLogger.swift
//  AirwallexCore
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirTracker
import Foundation

package enum AnalyticEvent {
    package enum Fields: String {
        case subtype
        case paymentIntentId
        case paymentMethod
        case consentId
        case supportedSchemes
        case bankName
        case message
        case value
        case eventType
        case supportedNetworks
        case providerId
        case duration
        case status
        case expressCheckout // boolean value
        case launchType // dropin, component, embedded_element, api
        case layout // tab, accordion, none
        case transactionMode // oneoff, recurring
        case showsApplePayAsPrimaryButton // boolean value
        case url
        case code
        case request
        case requestId
        case traceId
    }

    package enum EventType: String {
        case pageView = "page_view"
        case paymentMethodView = "payment_method_view"
        case action = "action"
        case paApiRequest = "pa_api_request"
        case paymentFailed = "payment_failed"
    }

    package enum PageView: String {
        case paymentMethodList = "payment_method_list"
        case applePaySheet = "apple_pay_sheet"
        case cvcScreen = "cvc_screen" // when cvc required for consent payment in API integration
        case webviewRedirect = "webview_redirect"
        case paymentRedirect = "payment_redirect"
        case shippingAddress = "shipping_address"
        case wechatRedirect = "wechat_redirect"
    }

    package struct PaymentMethodView: RawRepresentable {
        package static let applePay = PaymentMethodView(rawValue: PaymentMethodKeys.applePay)
        package static let card = PaymentMethodView(rawValue: PaymentMethodKeys.card)

        public let rawValue: String
        public init(rawValue: String) {
            self.rawValue = rawValue
        }
    }

    package enum Action: String {
        case selectPayment = "select_payment"
        case tapPayButton = "tap_pay_button"
        case cardPaymentValidation = "card_payment_validation"
        case toggleBillingAddress = "toggle_billing_address"
        case saveCard = "save_card"
        case selectBank = "select_bank"
        case paymentLaunched = "payment_launched"
        case paymentCanceled = "payment_canceled"
        case paymentSuccess = "payment_success"
        case paymentFailed = "payment_failed"
        case paymentInProgress = "payment_in_progress"
        case applePayAuthorized = "apple_pay_authorized"
        case applePayFinished = "apple_pay_finished"
    }
}

package protocol AnalyticsTracking: AnyObject {
    var extraCommonData: [String: Any] { get set }
    func info(eventName: String, extraInfo: [String: Any])
    func error(eventName: String, extraInfo: [String: Any])
}

public protocol ErrorLoggable: LocalizedError, CustomNSError {
    var eventName: String { get }
    var eventType: String? { get }
}

extension ErrorLoggable {
    var eventType: String? { return nil }
}

/// Raw API failure passed from `APIClient` so the logger can build the analytics payload.
package struct HTTPErrorLog {
    package let requestID: String?
    package let response: HTTPURLResponse?
    package let errorResponse: APIErrorResponse
    package let networkError: Error?
}

extension Tracker: AnalyticsTracking {}

package final class AnalyticsLogger {
    package static let shared = AnalyticsLogger()

    /// Defaults to `false`. Prints every event when set to `true`.
    package var verbose = false

    private var sdkMode: SDKMode = .production
    private var tracker: (any AnalyticsTracking)?
    private var sessionInfo: [String: Any]?

    /// Lets logger tests record events. Every other test run skips `record`.
    var recordsWhileTesting = false

    private init() {}

    /// Installs the tracker for `mode` and clears session-level info.
    /// The same mode keeps the current tracker.
    /// Pass `tracker` to record into a test double instead of AirTracker.
    package func updateTracker(mode: SDKMode, tracker: (any AnalyticsTracking)? = nil) {
        sessionInfo = nil
        if let tracker {
            sdkMode = mode
            self.tracker = tracker
            tracker.extraCommonData = commonData()
            return
        }
        guard sdkMode != mode || self.tracker == nil else { return }
        sdkMode = mode
        let created = Self.makeTracker(mode: mode)
        created.extraCommonData = commonData()
        self.tracker = created
    }

    package func setAccountID(_ accountID: String?) {
        guard let accountID, !accountID.isEmpty else { return }
        bindExtraCommonData(["accountId": accountID])
    }

    func bindSession(
        session: Session,
        extraInfo: [AnalyticEvent.Fields: Any]? = nil
    ) {
        let info = Self.buildSessionLevelInfo(session: session, extraInfo: extraInfo)
        bindSessionLevelInfo(info)
    }

    func bindSessionFields(_ fields: [AnalyticEvent.Fields: Any]) {
        let info = fields.reduce(into: [String: Any]()) { partialResult, pair in
            partialResult[pair.key.rawValue] = pair.value
        }
        bindSessionLevelInfo(info)
    }

    // MARK: - Typed Event Logging

    package static func bindSession(
        session: Session,
        extraInfo: [AnalyticEvent.Fields: Any]? = nil
    ) {
        shared.bindSession(session: session, extraInfo: extraInfo)
    }

    package static func bindSessionFields(_ fields: [AnalyticEvent.Fields: Any]) {
        shared.bindSessionFields(fields)
    }

    package static func log(
        pageView name: AnalyticEvent.PageView,
        extraInfo: [AnalyticEvent.Fields: Any]? = nil
    ) {
        let extraInfo = shared.payload(extraInfo: extraInfo, eventType: .pageView)
        shared.record(eventName: name.rawValue, extraInfo: extraInfo, isError: false)
    }

    package static func log(
        action name: AnalyticEvent.Action,
        extraInfo: [AnalyticEvent.Fields: Any]? = nil
    ) {
        let extraInfo = shared.payload(extraInfo: extraInfo, eventType: .action)
        shared.record(eventName: name.rawValue, extraInfo: extraInfo, isError: false)
    }

    package static func log(
        paymentMethodView name: String,
        extraInfo: [AnalyticEvent.Fields: Any]? = nil
    ) {
        log(paymentMethodView: AnalyticEvent.PaymentMethodView(rawValue: name), extraInfo: extraInfo)
    }

    package static func log(
        paymentMethodView name: AnalyticEvent.PaymentMethodView,
        extraInfo: [AnalyticEvent.Fields: Any]? = nil
    ) {
        let extraInfo = shared.payload(extraInfo: extraInfo, eventType: .paymentMethodView)
        shared.record(eventName: name.rawValue, extraInfo: extraInfo, isError: false)
    }

    package static func log(
        error: AirwallexError,
        extraInfo: [AnalyticEvent.Fields: Any]? = nil
    ) {
        SDKLogger.error(error)
        var info: [AnalyticEvent.Fields: Any] = error.additionalInfo
        if let apiDetails = error.apiDetails {
            info[.code] = apiDetails.code.flatMap { $0.isEmpty ? nil : $0 } ?? String(apiDetails.statusCode)
            if let requestId = apiDetails.requestId, !requestId.isEmpty {
                info[.requestId] = requestId
            }
            if let traceId = apiDetails.traceId, !traceId.isEmpty {
                info[.traceId] = traceId
            }
            if let urlString = apiDetails.url?.absoluteString, !urlString.isEmpty {
                info[.url] = urlString
            }
        }
        if !error.message.isEmpty {
            info[.message] = error.message
        }
        if let extraInfo {
            for (key, value) in extraInfo {
                info[key] = value
            }
        }
        let resolvedEventType: AnalyticEvent.EventType? = (error.apiDetails != nil) ? .paApiRequest : nil
        let eventName = error.apiDetails.flatMap { $0.requestName.isEmpty ? nil : $0.requestName } ?? error.code.rawValue
        let payload = shared.payload(extraInfo: info, eventType: resolvedEventType)
        shared.record(eventName: eventName, extraInfo: payload, isError: true)
    }

    package static func log(
        error: ErrorLoggable,
        extraInfo: [AnalyticEvent.Fields: Any]? = nil
    ) {
        var info: [AnalyticEvent.Fields: Any] = [.message: error.localizedDescription]
        if let eventType = error.eventType {
            info[.eventType] = eventType
        }
        if let extraInfo {
            for (key, value) in extraInfo {
                info[key] = value
            }
        }
        let payload = shared.payload(extraInfo: info, eventType: nil)
        shared.record(eventName: error.eventName, extraInfo: payload, isError: true)
    }

    package static func log(
        errorName: String,
        errorType: String? = nil,
        errorMessage: String? = nil,
        extraInfo: [AnalyticEvent.Fields: Any]? = nil
    ) {
        var info: [AnalyticEvent.Fields: Any] = [:]
        if let errorType {
            info[.eventType] = errorType
        }
        if let errorMessage {
            info[.message] = errorMessage
        }
        if let extraInfo {
            for (key, value) in extraInfo {
                info[key] = value
            }
        }
        let payload = shared.payload(extraInfo: info, eventType: nil)
        shared.record(eventName: errorName, extraInfo: payload, isError: true)
    }

    package func logError(withName eventName: String, additionalInfo: [String: Any]) {
        var extraInfo = sessionPayload()
        for (key, value) in additionalInfo {
            extraInfo[key] = value
        }
        record(eventName: eventName, extraInfo: extraInfo, isError: true)
    }

    package func logError(_ error: Error, withEventName eventName: String) {
        let nsError = error as NSError
        var extraInfo = sessionPayload()
        extraInfo["code"] = String(nsError.code)
        if !nsError.localizedDescription.isEmpty {
            extraInfo["message"] = nsError.localizedDescription
        }
        logError(withName: eventName, additionalInfo: extraInfo)
    }

    package func logRequestFailure(name: String, failure: HTTPErrorLog) {
        let statusCode = failure.response?.statusCode ?? -1
        let code = failure.errorResponse.code.flatMap { $0.isEmpty ? nil : $0 } ?? String(statusCode)
        let message = failure.errorResponse.message.flatMap { $0.isEmpty ? nil : $0 }
            ?? failure.networkError?.localizedDescription
        var info: [String: Any] = [
            "eventType": "pa_api_request",
            "code": code
        ]
        if let requestID = failure.requestID, !requestID.isEmpty {
            info["request_id"] = requestID
        }
        if let traceID = failure.response?.value(forHTTPHeaderField: "x-b3-traceid"), !traceID.isEmpty {
            info["trace_id"] = traceID
        }
        if let absoluteString = failure.response?.url?.absoluteString, !absoluteString.isEmpty {
            info["url"] = absoluteString
        }
        if let message, !message.isEmpty {
            info["message"] = message
        }
        logError(withName: name, additionalInfo: info)
    }

    // MARK: - Internal Helpers

    static func buildSessionLevelInfo(
        session: Session,
        extraInfo: [AnalyticEvent.Fields: Any]?
    ) -> [String: Any] {
        var dictionary: [AnalyticEvent.Fields: Any] = [
            .expressCheckout: session.isExpressCheckout,
            .transactionMode: session.transactionMode
        ]
        if let extraInfo {
            dictionary.merge(extraInfo, uniquingKeysWith: { _, new in new })
        }
        var info = dictionary.reduce(into: [String: Any]()) { partialResult, keyValuePair in
            partialResult[keyValuePair.key.rawValue] = keyValuePair.value
        }
        if let paymentIntentId = session.paymentIntentId {
            info[AnalyticEvent.Fields.paymentIntentId.rawValue] = paymentIntentId
        }
        return info
    }

    func trackerEnvironment() -> Environment {
        Self.environment(for: sdkMode)
    }

    // MARK: - Private Helpers

    private func bindSessionLevelInfo(_ info: [String: Any]) {
        var existing = sessionInfo ?? [:]
        for (key, value) in info {
            existing[key] = value
        }
        sessionInfo = existing
    }

    private func bindExtraCommonData(_ extraCommonData: [String: Any]) {
        guard let tracker else { return }
        var info = tracker.extraCommonData
        for (key, value) in extraCommonData {
            info[key] = value
        }
        tracker.extraCommonData = info
    }

    private func record(eventName: String, extraInfo: [String: Any], isError: Bool) {
        guard PaymentContext.isAnalyticsEnabled else { return }
        guard let tracker else { return }
        guard recordsWhileTesting || !ProcessInfo.isRunningUnitTest else { return }
        if isError {
            tracker.error(eventName: eventName, extraInfo: extraInfo)
        } else {
            tracker.info(eventName: eventName, extraInfo: extraInfo)
        }
        guard verbose else { return }
        SDKLogger.debug("\(eventName), extraInfo: \(extraInfo)")
    }

    private func payload(extraInfo: [AnalyticEvent.Fields: Any]?, eventType: AnalyticEvent.EventType?) -> [String: Any] {
        var result = sessionPayload()
        if let extraInfo {
            for (key, value) in extraInfo {
                result[key.rawValue] = value
            }
        }
        if let eventType {
            result[AnalyticEvent.Fields.eventType.rawValue] = eventType.rawValue
        }
        return result
    }

    private func sessionPayload() -> [String: Any] {
        sessionInfo ?? [:]
    }

    private func commonData() -> [String: Any] {
        var data: [String: Any] = ["framework": "native"]
        let bundle = Bundle.main
        let merchantAppName = (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (bundle.object(forInfoDictionaryKey: "CFBundleName") as? String)
        if let merchantAppName, !merchantAppName.isEmpty {
            data["merchantAppName"] = merchantAppName
        }
        if let merchantAppVersion = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
           !merchantAppVersion.isEmpty {
            data["merchantAppVersion"] = merchantAppVersion
        }
        return data
    }

    private static func makeTracker(mode: SDKMode) -> any AnalyticsTracking {
        Tracker(
            config: Config(
                appName: "pa_mobile_sdk",
                appVersion: SDKVersion.current,
                environment: environment(for: mode)
            )
        )
    }

    private static func environment(for mode: SDKMode) -> Environment {
        switch mode {
        case .staging:
            return .staging
        case .production:
            return .prod
        case .preview:
            return .preview
        }
    }
}
