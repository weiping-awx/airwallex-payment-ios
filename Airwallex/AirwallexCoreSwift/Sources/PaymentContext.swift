//
//  PaymentContext.swift
//  AirwallexCoreSwift
//
//  Created by Weiping Li on 29/9/26.
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
import UIKit

public struct PaymentContext {
    /// Analytics collection. Defaults to `true`. Turning this off also skips console and file logs.
    public static var isAnalyticsEnabled = true

    /// Writes SDK logs to Documents/AirwallexSDK.log. Defaults to `false`.
    public static var isLocalLogFileEnabled = false

    package let session: Session
    package let hostViewController: UIViewController?
    package let apiClient: any APIClientProtocol

    package init(
        session: Session,
        hostViewController: UIViewController?,
        apiClient: (any APIClientProtocol)? = nil
    ) {
        self.session = session
        self.hostViewController = hostViewController
        RiskLauncher.startIfNeeded(mode: session.mode, clientSecret: session.paymentIntent?.clientSecret)
        AnalyticsLogger.shared().initializeTracker(forMode: session.mode)
        self.apiClient = apiClient ?? APIClient(session: session)
    }

    @MainActor
    package func dismissPresented(animated: Bool = true) {
        hostViewController?.presentedViewController?.dismiss(animated: animated)
    }
}
