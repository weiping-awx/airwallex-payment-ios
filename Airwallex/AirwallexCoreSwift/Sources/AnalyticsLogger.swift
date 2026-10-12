//
//  AnalyticsLogger.swift
//  AirwallexCoreSwift
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import AirTracker
#if canImport(AirwallexCore)
import AirwallexCore
#endif
import Foundation

protocol AnalyticsTracking: AnyObject {
    var extraCommonData: [String: Any] { get set }
    func info(eventName: String, extraInfo: [String: Any])
    func error(eventName: String, extraInfo: [String: Any])
}

extension Tracker: AnalyticsTracking {}

package final class AnalyticsLogger {
    /// Defaults to `false`. Prints every event when set to `true`.
    package var verbose = false

    private static let sharedLogger = AnalyticsLogger()

    private var sdkMode: AirwallexSDKMode = .productionMode
    private var tracker: (any AnalyticsTracking)?
    private var accountID: String?
    private var session: Session?
    private var sessionInfo: [String: Any]?

    /// Lets logger tests record events. Every other test run skips `record`.
    var recordsWhileTesting = false

    /// Replaced in tests so they can supply a fake tracker before `initializeTracker(forMode:)`.
    var makeTracker: (AirwallexSDKMode) -> any AnalyticsTracking = { mode in
        Tracker(
            config: Config(
                appName: "pa_mobile_sdk",
                appVersion: AWXSDKVersion(),
                environment: AnalyticsLogger.environment(for: mode)
            )
        )
    }

    package static func shared() -> AnalyticsLogger {
        sharedLogger
    }

    /// Creates the tracker for `mode`. Recreates it when analytics is enabled and the mode changes.
    package func initializeTracker(forMode mode: AirwallexSDKMode) {
        let modeChanged = sdkMode != mode
        sdkMode = mode
        guard Airwallex.analyticsEnabled() else { return }
        if tracker != nil, !modeChanged { return }
        let existingData = tracker?.extraCommonData
        let created = makeTracker(mode)
        created.extraCommonData = existingData ?? commonData()
        tracker = created
    }

    package func setAccountID(_ accountID: String?) {
        self.accountID = accountID
        guard tracker != nil, let accountID, !accountID.isEmpty else { return }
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

    package func logError(
        withName eventName: String,
        url: URL,
        response: AWXAPIErrorResponse,
        additionalInfo: [String: Any]?
    ) {
        var extraInfo = payload(additionalInfo: additionalInfo, eventType: "pa_api_request")
        if !url.absoluteString.isEmpty {
            extraInfo["url"] = url.absoluteString
        }
        if !response.code.isEmpty {
            extraInfo["code"] = response.code
        }
        if !response.message.isEmpty {
            extraInfo["message"] = response.message
        }
        logError(withName: eventName, additionalInfo: extraInfo)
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

    package func bindSession(_ session: Session, additionalInfo: [String: Any]?) {
        self.session = session
        sessionInfo = additionalInfo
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
        let isRunningUnitTest = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        guard recordsWhileTesting || !isRunningUnitTest else { return }
        if isError {
            tracker?.error(eventName: eventName, extraInfo: extraInfo)
        } else {
            tracker?.info(eventName: eventName, extraInfo: extraInfo)
        }
        logVerbose(name: eventName, info: extraInfo)
    }

    private func logVerbose(name: String, info: [String: Any]) {
        guard verbose else { return }
        debugLog("\(name), extraInfo: \(info)")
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
        var info = sessionInfo ?? [:]
        if let paymentIntentId = session?.paymentIntentId {
            info["paymentIntentId"] = paymentIntentId
        }
        return info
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
        if let accountID, !accountID.isEmpty {
            data["accountId"] = accountID
        }
        return data
    }

    private static func environment(for mode: AirwallexSDKMode) -> Environment {
        switch mode {
        case .demoMode:
            return .demo
        case .stagingMode:
            return .staging
        case .productionMode:
            return .prod
        case .previewMode:
            return .preview
        }
    }
}
