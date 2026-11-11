//
//  ApplePayProvider.swift
//  AirwallexPayment
//
//  Created by Weiping Li on 21/8/25.
//  Copyright © 2025 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
#if canImport(AirwallexCoreSwift)
import AirwallexCoreSwift
#endif
import AirwallexRisk
import Foundation
import PassKit
import UIKit

/// Abstracts `PKPaymentAuthorizationController` for testability.
protocol PaymentAuthorizationControlling: AnyObject {
    var delegate: PKPaymentAuthorizationControllerDelegate? { get set }
    func present() async -> Bool
    func dismiss() async
}

extension PKPaymentAuthorizationController: PaymentAuthorizationControlling {}

/// Factory for creating `PaymentAuthorizationControlling` instances.
protocol PaymentAuthorizationControllerFactory {
    func makeController(paymentRequest: PKPaymentRequest) -> PaymentAuthorizationControlling?
}

struct DefaultPaymentAuthorizationControllerFactory: PaymentAuthorizationControllerFactory {
    func makeController(paymentRequest: PKPaymentRequest) -> PaymentAuthorizationControlling? {
        /// PKPaymentAuthorizationController's initializer is nonnull,
        /// so use PKPaymentAuthorizationViewController instead.
        guard PKPaymentAuthorizationViewController(paymentRequest: paymentRequest) != nil else {
            return nil
        }
        return PKPaymentAuthorizationController(paymentRequest: paymentRequest)
    }
}

/// `ApplePayProvider` is a Swift implementation of the Apple Pay payment provider.
/// It handles payment method with Apple Pay, providing a more Swift-idiomatic interface.
@MainActor
final class ApplePayProvider: NSObject, PaymentProvider {
    
    /// Represents the current state of the Apple Pay payment flow
    enum PaymentState {
        /// initial status
        case notPresented
        /// payment sheet displayed but not authorized
        case notStarted
        /// payment authorized but payment intent not confirmed
        case pending
        /// payment intent confirmed (success or failure)
        case complete((any PaymentResultResponse)?, Error?)
    }
    
    /// Indicates whether the apple pay sheet dismiss in .pending status
    /// which can happen when app accidentily go to background when apple pay authorized but
    /// provider still sending request for confirming payment intent, in this case we will not receive paymentAuthorizationControllerDidFinish
    /// callback after request complete, so we will depend on this flag to complete the async flow
    private var didDismissWhilePending = false
    
    /// The current state of the payment process
    private(set) var paymentState: PaymentState = .notPresented
    
    private var flowContinuation: CheckedContinuation<PaymentResult, Never>?

    /// Test-only hook invoked after `startPayment()` has stored its continuation and suspended.
    /// Tests use it to continue the flow without polling. Production leaves this nil.
    var onFlowSuspended: (@MainActor () -> Void)?
    
    /// Determines if the provider can handle the given session and payment method
    /// - Parameters:
    ///   - session: The session to check
    ///   - paymentMethod: The payment method to check
    /// - Returns: True if the provider can handle the session and payment method
    nonisolated static func canHandle(_ session: Session, paymentMethod: PaymentMethodTypeConfig) -> Bool {
        do {
            try ApplePayProvider.validate(paymentMethodType: paymentMethod, session: session)
            return true
        } catch {
            return false
        }
    }
    
    let context: PaymentContext
    private let controllerFactory: PaymentAuthorizationControllerFactory
    private var currentController: PaymentAuthorizationControlling?
    private let providerId = UUID().uuidString
    private var startTime = Date()

    private var extraEventInfo: [AnalyticEvent.Fields: Any] {
        [
            .providerId: providerId,
            .duration: Date().timeIntervalSince(startTime),
            .status: paymentState.statusName,
            .supportedNetworks: session.applePayOptions?.supportedNetworks ?? [],
        ]
    }

    init(context: PaymentContext,
         controllerFactory: PaymentAuthorizationControllerFactory = DefaultPaymentAuthorizationControllerFactory()) {
        self.context = context
        self.controllerFactory = controllerFactory
        super.init()
    }
    
    /// Launch Apple Pay sheet to confirm the payment intent
    func startPayment() async -> PaymentResult {
        guard flowContinuation == nil else {
            return .failure("startPayment should only be called once; create a new instance of ApplePayProvider for every transaction.".asError())
        }
        startTime = Date()
        do {
            try ApplePayProvider.validate(paymentMethodType: nil, session: session)
        } catch {
            return .failure(error)
        }
        paymentState = .notPresented
        didDismissWhilePending = false

        let request: PKPaymentRequest
        do {
            request = try session.makePaymentRequestOrError()
        } catch {
            return .failure(error)
        }

        SDKLogger.info("start apple pay")
        guard currentController == nil else {
            assert(false, "startPayment should only be called once; create a new instance of ApplePayProvider every time you present Apple Pay.")
            return .failure("startPayment should only be called once.".asError())
        }
        guard let controller = controllerFactory.makeController(paymentRequest: request) else {
            let error = "Failed to initialize Apple Pay Controller.".asError()
            AnalyticsLogger.log(
                errorName: "apple_pay_sheet",
                errorMessage: error.rawValue,
                extraInfo: extraEventInfo
            )
            return .failure(error)
        }
        controller.delegate = self
        currentController = controller

        let presented = await controller.present()
        guard presented else {
            let error = "Failed to present Apple Pay Controller.".asError()
            AnalyticsLogger.log(
                errorName: "apple_pay_sheet",
                errorMessage: error.rawValue,
                extraInfo: extraEventInfo
            )
            return .failure(error)
        }

        // Log risk event
        RiskLogger.log(.showApplePay, screen: .applePay)
        SDKLogger.info("Show apple pay")
        paymentState = .notStarted
        AnalyticsLogger.log(
            pageView: .applePaySheet,
            extraInfo: extraEventInfo
        )

        return await withCheckedContinuation { continuation in
            flowContinuation = continuation
            guard let onFlowSuspended else { return }
            Task { @MainActor in
                onFlowSuspended()
            }
        }
    }

    func handleControllerDidAuthorize(payment: PKPayment) async -> PKPaymentAuthorizationResult {
        SDKLogger.info()
        AnalyticsLogger.log(action: .applePayAuthorized, extraInfo: extraEventInfo)
        let method = AWXPaymentMethod()
        method.type = PaymentMethodKeys.applePay
        method.customerId = session.customerId

        let billingPayload = payment.billingContact?.payloadForRequest()
        do {
            let applePayParams = try payment.token.payloadForRequest(withBilling: billingPayload)
            method.appendAdditionalParams(applePayParams)
            paymentState = .pending
            let request = try await createConfirmIntentRequest(
                method: method,
                consent: nil,
                consentOptions: session.paymentConsentOptions
            )
            let response: any PaymentResultResponse
            if session.isCheckoutSession {
                let checkoutResponse = try await apiClient.confirmCheckoutSession(request)
                session.apply(checkoutResponse)
                response = checkoutResponse
            } else {
                response = PaymentIntentResult(try await apiClient.confirmPaymentIntent(request))
            }
            paymentState = .complete(response, nil)
            if didDismissWhilePending {
                AnalyticsLogger.log(action: .applePayFinished, extraInfo: extraEventInfo)
                await finishPayment()
            }
            return PKPaymentAuthorizationResult(status: .success, errors: nil)
        } catch {
            paymentState = .complete(nil, error)
            if didDismissWhilePending {
                AnalyticsLogger.log(action: .applePayFinished, extraInfo: extraEventInfo)
                await finishPayment()
            }
            return PKPaymentAuthorizationResult(status: .failure, errors: [error])
        }
    }

    func handleControllerDidFinish(_ controller: PaymentAuthorizationControlling) async {
        await controller.dismiss()
        AnalyticsLogger.log(action: .applePayFinished, extraInfo: extraEventInfo)
        switch paymentState {
        case .notPresented:
            SDKLogger.info("Apple pay sheet did finished at not presented status")
            resumeFlow(.failure("Failed to present Apple Pay Controller.".asError()))
        case .notStarted:
            SDKLogger.info("Apple pay sheet did finished at not started status (cancelled)")
            resumeFlow(.cancel)
        case .pending:
            SDKLogger.info("Apple pay sheet did finished at pending status (confirming payment intent)")
            didDismissWhilePending = true
        case .complete:
            SDKLogger.info("Apple pay sheet did finished at complete status")
            await finishPayment()
        }
    }

    private func finishPayment() async {
        switch paymentState {
        case .complete(let response, let error):
            let result = await handlePaymentResponse(response, error: error)
            resumeFlow(result)
        default:
            assert(false, "should never happen")
            resumeFlow(.failure("Missing confirm intent response.".asError()))
        }
    }

    private func resumeFlow(_ result: PaymentResult) {
        guard let continuation = flowContinuation else { return }
        flowContinuation = nil
        continuation.resume(returning: result)
    }
}

// MARK: - PKPaymentAuthorizationControllerDelegate

extension ApplePayProvider: @preconcurrency PKPaymentAuthorizationControllerDelegate {

    func presentationWindow(for controller: PKPaymentAuthorizationController) -> UIWindow? {
        context.presentingViewController?.view.window ?? UIApplication.shared.activeKeyWindow
    }

    func paymentAuthorizationController(_ controller: PKPaymentAuthorizationController,
                                        didAuthorizePayment payment: PKPayment) async -> PKPaymentAuthorizationResult {
        await handleControllerDidAuthorize(payment: payment)
    }

    nonisolated func paymentAuthorizationControllerDidFinish(_ controller: PKPaymentAuthorizationController) {
        Task { @MainActor in
            await handleControllerDidFinish(controller)
        }
    }
}

// MARK: - Validation

extension ApplePayProvider {
    nonisolated enum ValidationError: CustomNSError, LocalizedError {
        case invalidMethodType(String)
        case invalidSession(underlyingError: Error)
        case invalidApplePayOptions(String)
        case applePayNotSupported(String)

        // CustomNSError - for objc
        static var errorDomain: String {
            AWXSDKErrorDomain
        }

        var errorUserInfo: [String: Any] {
            [NSLocalizedDescriptionKey: errorDescription]
        }

        // LocalizedError - for error.localizedDescription
        var errorDescription: String {
            switch self {
            case .invalidMethodType(let message):
                return message
            case .invalidSession(let error):
                return error.localizedDescription
            case .invalidApplePayOptions(let message):
                return message
            case .applePayNotSupported(let message):
                return message
            }
        }
    }

    nonisolated static func validate(paymentMethodType: PaymentMethodTypeConfig?, session: Session) throws {
        if let methodType = paymentMethodType {
            guard methodType.name == PaymentMethodKeys.applePay else {
                let localizedString = "Invalid payment method name %@ for apple pay"
                let message = String(format: localizedString, methodType.name)
                throw ValidationError.invalidMethodType(message)
            }
        }

        do {
            try session.validate()
        } catch {
            throw ValidationError.invalidSession(underlyingError: error)
        }

        guard let options = session.applePayOptions else {
            throw ValidationError.invalidApplePayOptions(
                "Missing Apple Pay options in session."
            )
        }

        guard !options.merchantIdentifier.isEmpty else {
            throw ValidationError.invalidApplePayOptions(
                "Apple Pay Merchant ID required"
            )
        }

        let networks = Set(ApplePayOptions.defaultSupportedNetworks)
        for network in options.supportedNetworks where !networks.contains(network) {
            let localizedString = "Payment network %@ not supported"
            let message = String(format: localizedString, network.rawValue)
            throw ValidationError.invalidApplePayOptions(message)
        }

        guard PKPaymentAuthorizationController.canMakePayments() else {
            throw ValidationError.applePayNotSupported(
                "Payment not supported via Apple Pay."
            )
        }

        if session.transactionMode == TransactionMode.recurring {
            guard session.paymentConsentOptions?.nextTriggeredBy != .customer else {
                throw ValidationError.applePayNotSupported(
                    "CIT not supported by Apple Pay"
                )
            }
        }
    }
}

private extension ApplePayProvider.PaymentState {
    var statusName: String {
        switch self {
        case .notPresented: return "notPresented"
        case .notStarted: return "notStarted"
        case .pending: return "pending"
        case .complete: return "complete"
        }
    }
}
