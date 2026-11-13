//
//  AnalyticsLogger.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirTracker
import Foundation

package protocol AnalyticsTracking: AnyObject {
    var extraCommonData: [String: Any] { get set }
    func info(eventName: String, extraInfo: [String: Any])
    func error(eventName: String, extraInfo: [String: Any])
}

extension Tracker: AnalyticsTracking {}

/// Raw API failure passed from `APIClient` so the logger can build the analytics payload.
package struct HTTPErrorLog {
    package let requestID: String?
    package let response: HTTPURLResponse?
    package let errorResponse: APIErrorResponse
    package let networkError: Error?
}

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

    package func logPageView(withName pageName: String, additionalInfo: [String: Any] = [:]) {
        let extraInfo = payload(additionalInfo: additionalInfo, eventType: "page_view")
        record(eventName: pageName, extraInfo: extraInfo, isError: false)
    }

    package func logPaymentMethodView(withName name: String, additionalInfo: [String: Any] = [:]) {
        let extraInfo = payload(additionalInfo: additionalInfo, eventType: "payment_method_view")
        record(eventName: name, extraInfo: extraInfo, isError: false)
    }

    package func logError(withName eventName: String, additionalInfo: [String: Any]) {
        let extraInfo = payload(additionalInfo: additionalInfo, eventType: nil)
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

    package func logAction(withName actionName: String, additionalInfo: [String: Any] = [:]) {
        let extraInfo = payload(additionalInfo: additionalInfo, eventType: "action")
        record(eventName: actionName, extraInfo: extraInfo, isError: false)
    }

    package func bindSessionLevelInfo(_ info: [String: Any]) {
        var existing = sessionInfo ?? [:]
        for (key, value) in info {
            existing[key] = value
        }
        sessionInfo = existing
    }

    package func bindExtraCommonData(_ extraCommonData: [String: Any]) {
        guard let tracker else { return }
        var info = tracker.extraCommonData
        for (key, value) in extraCommonData {
            info[key] = value
        }
        tracker.extraCommonData = info
    }

    func trackerEnvironment() -> Environment {
        Self.environment(for: sdkMode)
    }

    private func record(eventName: String, extraInfo: [String: Any], isError: Bool) {
        guard PaymentContext.isAnalyticsEnabled else { return }
        guard let tracker else { return }
        let isRunningUnitTest = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        guard recordsWhileTesting || !isRunningUnitTest else { return }
        if isError {
            tracker.error(eventName: eventName, extraInfo: extraInfo)
        } else {
            tracker.info(eventName: eventName, extraInfo: extraInfo)
        }
        guard verbose else { return }
        SDKLogger.debug("\(eventName), extraInfo: \(extraInfo)")
    }

    private func payload(additionalInfo: [String: Any]?, eventType: String?) -> [String: Any] {
        var extraInfo = sessionPayload()
        if let additionalInfo {
            for (key, value) in additionalInfo {
                extraInfo[key] = value
            }
        }
        if let eventType {
            extraInfo["eventType"] = eventType
        }
        return extraInfo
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

extension AnalyticsLogger {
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
}
