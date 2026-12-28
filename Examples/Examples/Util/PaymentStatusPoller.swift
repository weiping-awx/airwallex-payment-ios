//
//  PaymentStatusPoller.swift
//  Examples
//
//  Created by Claude on 2025/12/04.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import Airwallex
import Foundation
import UIKit

@MainActor
class PaymentStatusPoller {

    enum Target {
        case paymentIntent(id: String, clientSecret: String?)
        case checkoutSession(id: String)

        var id: String {
            switch self {
            case .paymentIntent(let id, _), .checkoutSession(let id):
                id
            }
        }
    }

    struct PollResult {
        let id: String
        let status: String
        let message: String
    }

    enum PollingError: Error {
        case apiError(Error)
        case timeout(lastStatus: String?)
    }

    private enum PollSnapshot {
        case terminal(PollResult)
        case pending(status: String)

        var status: String {
            switch self {
            case .terminal(let result): result.status
            case .pending(let status): status
            }
        }
    }

    private let target: Target
    private let apiClient: MerchantAPIClient
    private let maxPollingDuration: TimeInterval
    private let pollingInterval: TimeInterval

    private var pollingTask: Task<PollResult, Error>?
    private var wentToBackgroundDuringRequest = false

    init(
        target: Target,
        apiClient: MerchantAPIClient,
        maxPollingDuration: TimeInterval = 30,
        pollingInterval: TimeInterval = 5.0
    ) {
        self.target = target
        self.apiClient = apiClient
        self.maxPollingDuration = maxPollingDuration
        self.pollingInterval = pollingInterval

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appWillResignActive),
            name: UIApplication.willResignActiveNotification,
            object: nil
        )
    }

    @objc private func appWillResignActive() {
        wentToBackgroundDuringRequest = true
    }

    func poll() async throws -> PollResult {
        let task = Task {
            var activeElapsed: TimeInterval = 0
            var attempts = 0

            debugLog("Starting polling for \(target.id)")

            while true {
                try Task.checkCancellation()

                // Wait for app to be active; inactive time does not count toward timeout
                while UIApplication.shared.applicationState != .active {
                    debugLog("App not active, waiting...")
                    try await Task.sleep(nanoseconds: 1_000_000_000)
                    try Task.checkCancellation()
                }

                if wentToBackgroundDuringRequest {
                    wentToBackgroundDuringRequest = false
                }

                attempts += 1
                debugLog("Poll attempt #\(attempts)")
                let fetchStart = Date()
                let snapshot: PollSnapshot
                do {
                    snapshot = try await fetchSnapshot()
                } catch {
                    if wentToBackgroundDuringRequest {
                        debugLog("Request failed due to background, retrying...")
                        continue
                    }
                    debugLog("API error: \(error.localizedDescription)")
                    throw PollingError.apiError(error)
                }

                if !wentToBackgroundDuringRequest {
                    activeElapsed += Date().timeIntervalSince(fetchStart)
                }

                debugLog("Status: \(snapshot.status)")

                if case .terminal(let result) = snapshot {
                    debugLog("Final status reached: \(result.status)")
                    return result
                }

                if activeElapsed >= maxPollingDuration {
                    debugLog("Timeout after \(activeElapsed)s active, last status: \(snapshot.status)")
                    throw PollingError.timeout(lastStatus: snapshot.status)
                }

                // Wait before next poll using fixed interval, clamped to remaining active timeout
                let sleepDuration = min(pollingInterval, maxPollingDuration - activeElapsed)
                debugLog("Waiting \(sleepDuration)s before next poll...")
                let sleepStart = Date()
                try await Task.sleep(nanoseconds: UInt64(max(sleepDuration, 0) * 1_000_000_000))
                if !wentToBackgroundDuringRequest && UIApplication.shared.applicationState == .active {
                    activeElapsed += Date().timeIntervalSince(sleepStart)
                }
            }
        }

        pollingTask = task
        defer { pollingTask = nil }

        do {
            return try await task.value
        } catch {
            if error is CancellationError {
                throw PollingError.apiError(error)
            }
            throw error
        }
    }

    func stop() {
        debugLog("Polling stopped")
        pollingTask?.cancel()
        pollingTask = nil
    }

    private func fetchSnapshot() async throws -> PollSnapshot {
        switch target {
        case .paymentIntent(let intentId, let clientSecret):
            let intent = try await apiClient.retrievePaymentIntent(intentId, clientSecret: clientSecret)
            return Self.evaluate(paymentIntent: intent)
        case .checkoutSession(let sessionId):
            let session = try await apiClient.retrieveCheckoutSession(sessionId)
            return Self.evaluate(checkoutSession: session)
        }
    }

    private static func evaluate(paymentIntent intent: PaymentIntent) -> PollSnapshot {
        switch intent.status {
        case .succeeded, .requiresCapture, .cancelled:
            return .terminal(
                PollResult(
                    id: intent.id,
                    status: intent.status.rawValue,
                    message: intent.status.rawValue
                )
            )
        default:
            if let attempt = intent.latestPaymentAttempt, attempt.status == .failed {
                return .terminal(
                    PollResult(
                        id: intent.id,
                        status: attempt.status.rawValue,
                        message: attempt.failureDetails?.description ?? attempt.status.rawValue
                    )
                )
            }
            return .pending(status: intent.status.rawValue)
        }
    }

    private static func evaluate(checkoutSession session: CheckoutSession) -> PollSnapshot {
        switch session.status {
        case .completed, .cancelled, .expired:
            return .terminal(
                PollResult(
                    id: session.id,
                    status: session.status.rawValue,
                    message: session.status.rawValue
                )
            )
        default:
            return .pending(status: session.status.rawValue)
        }
    }

    private func debugLog(_ message: String) {
        #if DEBUG
        print("[PaymentStatusPoller] \(message)")
        #endif
    }
}
