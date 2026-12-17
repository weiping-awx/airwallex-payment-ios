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
        case checkoutSessionId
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
        case underlyingError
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

        package let rawValue: String
        package init(rawValue: String) {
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

extension Tracker: AnalyticsTracking {}

/// Per-`PaymentContext` analytics logger holding isolated session-level correlation metadata.
package final class AnalyticsSession: @unchecked Sendable {
    private let logger: AnalyticsLogger
    private let lock = NSLock()
    private var sessionInfo: [AnalyticEvent.Fields: Any] = [:]

    package init(logger: AnalyticsLogger = .shared) {
        self.logger = logger
    }

    package func bindSession(
        session: Session,
        extraInfo: [AnalyticEvent.Fields: Any]? = nil
    ) {
        let info = Self.buildSessionLevelInfo(session: session, extraInfo: extraInfo)
        bindSessionFields(info)
    }

    package func bindSessionFields(_ fields: [AnalyticEvent.Fields: Any]) {
        lock.lock()
        defer { lock.unlock() }
        for (key, value) in fields {
            sessionInfo[key] = value
        }
    }

    package func log(
        pageView name: AnalyticEvent.PageView,
        extraInfo: [AnalyticEvent.Fields: Any]? = nil
    ) {
        logger.info(
            eventName: name.rawValue,
            extraInfo: payload(extraInfo: extraInfo, eventType: .pageView)
        )
    }

    package func log(
        action name: AnalyticEvent.Action,
        extraInfo: [AnalyticEvent.Fields: Any]? = nil
    ) {
        logger.info(
            eventName: name.rawValue,
            extraInfo: payload(extraInfo: extraInfo, eventType: .action)
        )
    }

    package func log(
        paymentMethodView name: AnalyticEvent.PaymentMethodView,
        extraInfo: [AnalyticEvent.Fields: Any]? = nil
    ) {
        logger.info(
            eventName: name.rawValue,
            extraInfo: payload(extraInfo: extraInfo, eventType: .paymentMethodView)
        )
    }

    package func log(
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
        if let underlyingError = error.underlyingError {
            info[.underlyingError] = SDKLogger.sanitizedDescription(for: underlyingError)
        }
        if let extraInfo {
            for (key, value) in extraInfo {
                info[key] = value
            }
        }
        let resolvedEventType: AnalyticEvent.EventType? = (error.apiDetails != nil) ? .paApiRequest : nil
        let eventName = error.apiDetails.flatMap { $0.requestName.isEmpty ? nil : $0.requestName } ?? error.code.rawValue
        logger.error(
            eventName: eventName,
            extraInfo: payload(extraInfo: info, eventType: resolvedEventType)
        )
    }

    package static func log(
        pageView name: AnalyticEvent.PageView,
        extraInfo: [AnalyticEvent.Fields: Any]? = nil
    ) {
        AnalyticsSession().log(pageView: name, extraInfo: extraInfo)
    }

    package static func log(
        error: AirwallexError,
        extraInfo: [AnalyticEvent.Fields: Any]? = nil
    ) {
        AnalyticsSession().log(error: error, extraInfo: extraInfo)
    }

    static func buildSessionLevelInfo(
        session: Session,
        extraInfo: [AnalyticEvent.Fields: Any]?
    ) -> [AnalyticEvent.Fields: Any] {
        var info: [AnalyticEvent.Fields: Any] = [:]
        if !session.isCheckoutSession {
            info[.expressCheckout] = session.isExpressCheckout
            info[.transactionMode] = session.transactionMode.rawValue
        } else if let checkoutSession = session.checkoutSession {
            info[.transactionMode] = session.transactionMode.rawValue
            if let layout = checkoutSession.uiOptions?.layout?.type?.rawValue, !layout.isEmpty {
                info[.layout] = layout
            }
        }
        if let checkoutSessionId = session.checkoutSessionId {
            info[.checkoutSessionId] = checkoutSessionId
        }
        if let paymentIntentId = session.paymentIntentId, !paymentIntentId.isEmpty {
            info[.paymentIntentId] = paymentIntentId
        }
        if let extraInfo {
            info.merge(extraInfo, uniquingKeysWith: { _, new in new })
        }
        return info
    }

    private func payload(
        extraInfo: [AnalyticEvent.Fields: Any]?,
        eventType: AnalyticEvent.EventType?
    ) -> [AnalyticEvent.Fields: Any] {
        var merged = currentSessionInfo()
        if let extraInfo {
            for (key, value) in extraInfo {
                merged[key] = value
            }
        }
        if let eventType {
            merged[.eventType] = eventType.rawValue
        }
        return merged
    }

    private func currentSessionInfo() -> [AnalyticEvent.Fields: Any] {
        lock.lock()
        defer { lock.unlock() }
        return sessionInfo
    }
}

/// SDK analytics logger.
///
/// Exposed publicly so cross-platform SDK wrappers (such as React Native and Flutter)
/// can attach framework metadata via `AnalyticsLogger.shared.bindExtraCommonData(_:)`.
public final class AnalyticsLogger {
    /// Shared analytics logger instance.
    public static let shared = AnalyticsLogger()

    /// Defaults to `false`. Prints every event when set to `true`.
    package var verbose = false

    private var sdkMode: SDKMode = .production
    private var tracker: (any AnalyticsTracking)?

    /// Lets logger tests record events. Every other test run skips `record`.
    var recordsWhileTesting = false

    private init() {
        // Intentionally empty to enforce singleton usage via `shared`.
    }

    /// Installs the tracker for `mode`.
    /// The same mode keeps the current tracker.
    /// Pass `tracker` to record into a test double instead of AirTracker.
    package func updateTracker(mode: SDKMode, tracker: (any AnalyticsTracking)? = nil) {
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

    /// Merges additional common metadata into every subsequent analytics event.
    ///
    /// Intended for cross-platform SDK wrappers (e.g. `framework`, `pluginVersion`).
    public func bindExtraCommonData(_ extraCommonData: [String: Any]) {
        guard let tracker else { return }
        var info = tracker.extraCommonData
        for (key, value) in extraCommonData {
            info[key] = value
        }
        tracker.extraCommonData = info
    }

    func info(eventName: String, extraInfo: [AnalyticEvent.Fields: Any]) {
        record(eventName: eventName, extraInfo: extraInfo, isError: false)
    }

    func error(eventName: String, extraInfo: [AnalyticEvent.Fields: Any]) {
        record(eventName: eventName, extraInfo: extraInfo, isError: true)
    }

    // MARK: - Internal Helpers

    func trackerEnvironment() -> Environment {
        Self.environment(for: sdkMode)
    }

    // MARK: - Private Helpers

    private func record(eventName: String, extraInfo: [AnalyticEvent.Fields: Any], isError: Bool) {
        defer {
            if verbose || isError {
                SDKLogger.debug("\(eventName), extraInfo: \(mapToRaw(extraInfo))")
            }
        }
        guard PaymentContext.isAnalyticsEnabled else { return }
        guard let tracker else { return }
        guard recordsWhileTesting || !ProcessInfo.isRunningUnitTest else { return }
        let rawExtraInfo = mapToRaw(extraInfo)
        if isError {
            tracker.error(eventName: eventName, extraInfo: rawExtraInfo)
        } else {
            tracker.info(eventName: eventName, extraInfo: rawExtraInfo)
        }
    }

    private func mapToRaw(_ extraInfo: [AnalyticEvent.Fields: Any]) -> [String: Any] {
        extraInfo
            .reduce(into: [String: Any]()) { result, pair in
                result[pair.key.rawValue] = pair.value
            }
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
