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
import AirwallexRisk
import Foundation
import ObjectiveC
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
    func makeController(paymentRequest: PKPaymentRequest) -> PaymentAuthorizationControlling
}

struct DefaultPaymentAuthorizationControllerFactory: PaymentAuthorizationControllerFactory {
    func makeController(paymentRequest: PKPaymentRequest) -> PaymentAuthorizationControlling {
        PKPaymentAuthorizationController(paymentRequest: paymentRequest)
    }
}

/// `ApplePayProvider` is a Swift implementation of the Apple Pay payment provider.
/// It handles payment method with Apple Pay, providing a more Swift-idiomatic interface.
class ApplePayProvider: PaymentProvider {
    
    /// Represents the current state of the Apple Pay payment flow
    enum PaymentState {
        /// initial status
        case notPresented
        /// payment sheet displayed but not authorized
        case notStarted
        /// payment authorized but payment intent not confirmed
        case pending
        /// payment complete with success or failure
        case complete
    }
    
    /// Indicates whether a presentation failure has already been handled
    private var didHandlePresentationFail = false
    
    /// Indicates whether the apple pay sheet dismiss in .pending status
    /// which can happen when app accidentily go to background when apple pay authorized but
    /// provider still sending request for confirming payment intent, in this case we will not receive paymentAuthorizationControllerDidFinish
    /// callback after request complete, so we will depend on this flag to callback for payment status to delegate
    private var didDismissWhilePending = false
    
    /// The current state of the payment process
    private(set) var paymentState: PaymentState = .notPresented
    
    /// Result of confirm intent
    private var confirmIntentResponse: Result<AWXConfirmPaymentIntentResponse, Error>?
    
    /// Determines if the provider can handle the given session and payment method
    /// - Parameters:
    ///   - session: The session to check
    ///   - paymentMethod: The payment method to check
    /// - Returns: True if the provider can handle the session and payment method
    class func canHandle(_ session: Session, paymentMethod: AWXPaymentMethodType) -> Bool {
        do {
            try ApplePayProvider.validate(paymentMethodType: paymentMethod, session: session)
            return true
        } catch {
            return false
        }
    }
    
    private let controllerFactory: PaymentAuthorizationControllerFactory
    private var currentController: PaymentAuthorizationControlling?
    private weak var presentationKeyWindow: UIWindow?
    private let providerId = UUID().uuidString
    private var startTime = Date()

    private var extraEventInfo: [AnalyticEvent.Fields: Any] {
        [
            .providerId: providerId,
            .duration: Date().timeIntervalSince(startTime),
            .status: "\(paymentState)",
            .supportedNetworks: session.applePayOptions?.supportedNetworks ?? [],
        ]
    }

    init(delegate: any PaymentProviderDelegate,
         session: Session,
         apiClient: AWXAPIClient = AWXAPIClient(configuration: .shared()),
         controllerFactory: PaymentAuthorizationControllerFactory = DefaultPaymentAuthorizationControllerFactory()) {
        self.controllerFactory = controllerFactory
        super.init(
            delegate: delegate,
            session: session,
            apiClient: apiClient
        )
    }
    
    /// Launch Apple Pay sheet to confirm the payment intent
    func startPayment() throws {
        startTime = Date()
        try ApplePayProvider.validate(paymentMethodType: nil, session: session)
        paymentState = .notPresented
        didHandlePresentationFail = false
        didDismissWhilePending = false

        let request = try session.makePaymentRequestOrError()

        /// PKPaymentAuthorizationController's initializer is nonnull,
        /// so use PKPaymentAuthorizationViewController intead
        guard PKPaymentAuthorizationViewController(paymentRequest: request) != nil else {
            let error = "Failed to initialize Apple Pay Controller.".asError()
            AnalyticsLogger.log(
                errorName: "apple_pay_sheet",
                errorMessage: error.rawValue,
                extraInfo: extraEventInfo
            )
            delegate?.provider(self, didCompleteWith: .failure, error: error)
            return
        }
        debugLog("start apple pay")
        guard currentController == nil else {
            assert(false, "startPayment should only be called once; create a new instance of ApplePayProvider every time you present Apple Pay.")
            return
        }
        let controller = controllerFactory.makeController(paymentRequest: request)
        controller.delegate = self
        currentController = controller
        objc_setAssociatedObject(
            controller,
            &kApplePayContextAssociatedObjectKey,
            self,
            .OBJC_ASSOCIATION_RETAIN_NONATOMIC
        )

        Task { @MainActor in
            presentationKeyWindow = Self.findKeyWindow()
            delegate?.providerDidStartRequest(self)
            let presented = await controller.present()
            guard presented else {
                handlePresentationFail()
                return
            }
            
            // Log risk event
            RiskLogger.log(.showApplePay, screen: .applePay)
            debugLog("Show apple pay")
            paymentState = .notStarted
            AnalyticsLogger.log(
                pageView: .applePaySheet,
                extraInfo: extraEventInfo
            )
        }
    }

    /// Handle a failure to present the Apple Pay sheet
    private func handlePresentationFail() {
        if !didHandlePresentationFail {
            didHandlePresentationFail = true
            let error = "Failed to present Apple Pay Controller.".asError()
            AnalyticsLogger.log(
                errorName: "apple_pay_sheet",
                errorMessage: error.rawValue,
                extraInfo: extraEventInfo
            )
            delegate?.provider(self, didCompleteWith: .failure, error: error)

            if let currentController {
                objc_setAssociatedObject(
                    currentController as Any,
                    &kApplePayContextAssociatedObjectKey,
                    nil,
                    .OBJC_ASSOCIATION_RETAIN_NONATOMIC
                )
                self.currentController = nil
            }
        }
    }
    
    func handleControllerDidFinish() {
        Task { @MainActor in
            await currentController?.dismiss()
            AnalyticsLogger.log(action: .applePayFinished, extraInfo: extraEventInfo)
            switch paymentState {
            case .notPresented:
                debugLog("Apple pay sheet did finished at not presented status")
                self.delegate?.providerDidEndRequest(self)
                handlePresentationFail()
            case .notStarted:
                debugLog("Apple pay sheet did finished at not started status (cancelled)")
                self.delegate?.providerDidEndRequest(self)
                delegate?.provider(self, didCompleteWith: .cancel, error: nil)
            case .pending:
                debugLog("Apple pay sheet did finished at pending status (confirming payment intent)")
                // If UI disappears during the interaction with our API, we pass the state to the upper level
                // so in progress UI can be handled before we get the confirmed or failed intent
                delegate?.provider(self, didCompleteWith: .inProgress, error: nil)
                didDismissWhilePending = true
            case .complete:
                debugLog("Apple pay sheet did finished at complete status")
                guard let confirmIntentResponse else {
                    assert(false, "should never happen")
                    delegate?.provider(self, didCompleteWith: .failure, error: nil)
                    return
                }
                switch confirmIntentResponse {
                case .success(let response):
                    handleRequestComplete(response, error: nil)
                case .failure(let error):
                    handleRequestComplete(nil, error: error)
                }
            }
            if let currentController {
                objc_setAssociatedObject(
                    currentController as Any,
                    &kApplePayContextAssociatedObjectKey,
                    nil,
                    .OBJC_ASSOCIATION_RETAIN_NONATOMIC
                )
                self.currentController = nil
            }
        }
    }

    @MainActor func confirmIntent(payment: PKPayment) async -> PKPaymentAuthorizationResult {
        debugLog()
        AnalyticsLogger.log(action: .applePayAuthorized, extraInfo: extraEventInfo)
        let method = AWXPaymentMethod()
        method.type = AWXApplePayKey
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
            let response: AWXConfirmPaymentIntentResponse = try await apiClient.sendRequest(request)
            confirmIntentResponse = Result.success(response)
            paymentState = .complete
            if didDismissWhilePending {
                AnalyticsLogger.log(action: .applePayFinished, extraInfo: extraEventInfo)
                handleRequestComplete(response, error: nil)
            }
            return PKPaymentAuthorizationResult(status: .success, errors: nil)
        } catch {
            confirmIntentResponse = Result.failure(error)
            paymentState = .complete
            if didDismissWhilePending {
                AnalyticsLogger.log(action: .applePayFinished, extraInfo: extraEventInfo)
                handleRequestComplete(nil, error: error)
            }
            return PKPaymentAuthorizationResult(status: .failure, errors: [error])
        }
    }
}

// MARK: - PKPaymentAuthorizationControllerDelegate

extension ApplePayProvider: PKPaymentAuthorizationControllerDelegate {

    func presentationWindow(for controller: PKPaymentAuthorizationController) -> UIWindow? {
        presentationKeyWindow
    }

    @MainActor static func findKeyWindow() -> UIWindow? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }
    }

    func paymentAuthorizationController(_ controller: PKPaymentAuthorizationController,
                                        didAuthorizePayment payment: PKPayment) async -> PKPaymentAuthorizationResult {
        await confirmIntent(payment: payment)
    }
    
    func paymentAuthorizationControllerDidFinish(_ controller: PKPaymentAuthorizationController) {
        assert(controller === currentController)
        handleControllerDidFinish()
    }
}

// MARK: - Validation

extension ApplePayProvider {
    enum ValidationError: CustomNSError, LocalizedError {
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

    class func validate(paymentMethodType: AWXPaymentMethodType?, session: Session) throws {
        if let methodType = paymentMethodType {
            guard methodType.name == AWXApplePayKey else {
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

        let networks = Set(AWXApplePaySupportedNetworks())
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

        if session.transactionMode == AWXPaymentTransactionModeRecurring {
            guard session.paymentConsentOptions?.nextTriggeredBy != .customerType else {
                throw ValidationError.applePayNotSupported(
                    "CIT not supported by Apple Pay"
                )
            }
        }
    }
}

private var kApplePayContextAssociatedObjectKey = 0
