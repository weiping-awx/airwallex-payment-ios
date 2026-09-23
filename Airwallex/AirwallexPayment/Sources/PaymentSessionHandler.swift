//
//  PaymentSessionHandler.swift
//  Airwallex
//
//  Created by Weiping Li on 2024/12/13.
//  Copyright © 2024 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
#if canImport(AirwallexCoreSwift)
import AirwallexCoreSwift
#endif
import UIKit

/// A low-level API handler for managing Airwallex payment sessions.
///
/// `PaymentSessionHandler` provides direct control over payment processing without pre-built UI components.
/// It's designed for developers who want to implement custom payment flows while leveraging Airwallex's
/// payment processing capabilities.
///
/// ## Usage
/// ```swift
/// let handler = PaymentSessionHandler(
///     session: session,
///     viewController: self
/// )
/// 
/// // Handle card payment
/// let result = await handler.startCardPayment(
///     with: card,
///     billing: billing,
///     saveCard: true
/// )
///
/// // Handle Apple Pay
/// let result = await handler.startApplePay()
/// ```
///
/// This class handles:
/// - Direct payment method processing
/// - Payment result callbacks
/// - Error handling and validation
/// - Custom payment flow integration
@MainActor
public class PaymentSessionHandler: NSObject {
    private let launchSubtype = "api"
    enum ValidationError: ErrorLoggable {
        case invalidPayment(underlyingError: Error)
        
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
            case let .invalidPayment(underlyingError: error):
                return error.localizedDescription
            }
        }
        
        var eventName: String {
            return "session_handler_error"
        }
        
        var eventType: String? {
            return "payment_validation_failure"
        }
    }
    let context: PaymentContext

    var session: Session {
        context.session as! Session
    }

    var viewController: UIViewController {
        context.hostViewController ?? UIViewController.topMost ?? UIViewController()
    }

    /// Initializes a `PaymentSessionHandler` with a payment session and an optional view controller from which the payment is initiated.
    /// The API client uses the shared configuration.
    /// - Parameters:
    ///   - session: The payment session containing relevant transaction details.
    ///   - viewController: The view controller that initiates the payment process. If `nil`, the topmost visible view controller is captured now.
    @objc public convenience init(session: Session,
                                  viewController: UIViewController? = nil) {
        self.init(
            context: PaymentContext(
                session: session,
                hostViewController: viewController ?? UIViewController.topMost,
                apiClient: AWXAPIClient(configuration: .shared())
            )
        )
    }

    lazy var providerFactory: ProviderFactoryProtocol = ProviderFactory()

    /// Internal initializer for UI integration.
    /// - Parameter context: The payment context captured for this handler. Providers reuse this instance.
    package init(context: PaymentContext) {
        self.context = context
    }
}

/// expose for low-level API integration
public extension PaymentSessionHandler {
    /// Initiates an Apple Pay transaction.
    /// This method sets up and starts the Apple Pay payment flow.
    func startApplePay() async -> AirwallexPaymentResult {
        logPaymentLaunched(AWXApplePayKey)
        return await confirmApplePay()
    }

    /// Initiates a card payment transaction.
    /// The caller owns any loading UI around this await. The result is returned here, including a consent ID when one was created.
    /// - Parameters:
    ///   - card: The card details required for processing the payment.
    ///   - billing: Billing information for the transaction (optional).
    ///   - saveCard: A boolean indicating whether to save the card for future transactions (default is `false`).
    func startCardPayment(with card: AWXCard,
                          billing: AWXPlaceDetails?,
                          saveCard: Bool = false) async -> AirwallexPaymentResult {
        logPaymentLaunched(AWXCardKey)
        return await confirmCardPayment(with: card, billing: billing, saveCard: saveCard)
    }

    /// Initiates a consent-based payment using a previously obtained payment consent object.
    ///
    /// This method processes payments with different behaviors based on the session type and consent configuration:
    /// - **Recurring sessions**: Creates a new consent and confirms payment using the existing payment method
    /// - **One-off sessions with MIT consent**: Creates a new CIT consent and confirms the payment intent
    /// - **One-off sessions with CIT consent**: Processes as a standard subsequent one-off transaction
    ///
    /// **Important**: Consents with `numberType` "PAN" may require additional user input (such as CVC) for security validation.
    /// The SDK will automatically prompt for required information when necessary.
    ///
    /// - Parameter consent: The payment consent object retrieved from the server that authorizes this transaction.
    ///                     This consent must be valid and not expired.
    func startConsentPayment(with consent: AWXPaymentConsent) async -> AirwallexPaymentResult {
        logPaymentLaunched(AWXCardKey, extraInfo: [.consentId: consent.id])
        return await confirmConsentPayment(with: consent)
    }

    /// Initiates a consent-based subsequent one-off payment using a consent identifier with optional CVC requirement.
    ///
    /// Use this method when you have stored the consent ID and want to control whether CVC input is required.
    ///
    /// **CVC Requirement Guidelines:**
    /// - Set `requiresCVC` to `true` when the consent's `numberType` is "PAN" for enhanced security
    /// - Set `requiresCVC` to `false` for tokenized payment methods that don't require CVC re-entry
    ///
    /// - Parameters:
    ///   - consentId: The unique identifier of the previously created payment consent.
    ///   - requiresCVC: Whether to prompt the user for CVC input. Defaults to `false`.
    ///                  Set to `true` for PAN-type consents that require CVC validation.
    func startConsentPayment(withId consentId: String, requiresCVC: Bool = false) async -> AirwallexPaymentResult {
        logPaymentLaunched(AWXCardKey, extraInfo: [.consentId: consentId])
        return await confirmConsentPayment(withId: consentId, requiresCVC: requiresCVC)
    }

    /// Initiates a schema-based payment transaction.
    /// The caller owns any loading UI around this await. The result is returned here, including `.inProgress` after a redirect is opened and a consent ID when one was created.
    /// You should collect all information from your user before calling this api
    /// - Parameters:
    ///   - name: The name of the payment method, as defined by the payment platform.
    ///   - additionalInfo: A dictionary containing any additional data required for processing the payment.
    func startRedirectPayment(with name: String, additionalInfo: [String: String]?) async -> AirwallexPaymentResult {
        logPaymentLaunched(name)
        return await confirmRedirectPayment(with: name, additionalInfo: additionalInfo)
    }
}

/// expose for low-level API integration
@objc public extension PaymentSessionHandler {
    class func canHandle(methodType: AWXPaymentMethodType, session: Session) -> Bool {
        guard session.transactionMode == methodType.transactionMode,
              !methodType.displayName.isEmpty,
              !methodType.name.isEmpty else {
            return false
        }
        
        if methodType.name == AWXCardKey {
            return CardProvider.canHandle(session, paymentMethod: methodType)
        }
        if methodType.name == AWXApplePayKey {
            return ApplePayProvider.canHandle(session, paymentMethod: methodType)
        }
        if methodType.name == AWXWeChatPayKey {
            guard loadWeChatPayActionProviderClass() != nil else {
                return false
            }
            return LPMProvider.canHandle(session, paymentMethod: methodType)
        }
        return LPMProvider.canHandle(session, paymentMethod: methodType)
    }
}

// for internal usage
package extension PaymentSessionHandler {
    /// Initiates an Apple Pay transaction.
    func confirmApplePay() async -> AirwallexPaymentResult {
        let provider = providerFactory.applePayProvider(
            context: context
        )
        let result = await provider.startPayment()
        logPaymentComplete(methodName: AWXApplePayKey, status: result.status, error: result.error)
        return result
    }
    
    /// Initiates a card payment transaction.
    /// This method sets up and confirms a card-based payment, including optional billing and card-saving preferences.
    /// - Parameters:
    ///   - card: The card details required for processing the payment.
    ///   - billing: Billing information for the transaction (optional). Required if requiredBillingContactFields is not `.none`
    ///   - saveCard: A boolean indicating whether to save the card for future transactions (default is `false`).
    func confirmCardPayment(with card: AWXCard,
                            billing: AWXPlaceDetails?,
                            saveCard: Bool = false) async -> AirwallexPaymentResult {
        let provider = providerFactory.cardProvider(context: context)
        let result = await provider.confirmIntentWithCard(
            card,
            billing: billing,
            saveCard: saveCard
        )
        logPaymentComplete(methodName: AWXCardKey, status: result.status, error: result.error)
        return result
    }
    
    /// Initiates a payment using AWXPaymentConsent
    /// This method processes a payment using a previously obtained payment consent, which may require additional input such as a CVC.
    /// - Parameters:
    ///   - consent: The payment consent retrieved from the server, authorizing this transaction.
    ///   If The payment method details, which may require additional input such as a CVC for validation.
    func confirmConsentPayment(with consent: AWXPaymentConsent) async -> AirwallexPaymentResult {
        let cardProvider = providerFactory.cardProvider(context: context)
        let result = await cardProvider.confirmIntentWithConsent(consent)
        logPaymentComplete(methodName: AWXCardKey, status: result.status, error: result.error)
        return result
    }
    
    /// Initiates a payment using a consent ID.
    /// - Parameter consentId: The previously generated consent identifier.
    func confirmConsentPayment(withId consentId: String, requiresCVC: Bool = false) async -> AirwallexPaymentResult {
        assert(session.paymentConsentOptions == nil, "If you want to generate a new consent from an existing one, confirm using the payment consent object instead of just the consent ID.")
        let cardProvider = providerFactory.cardProvider(context: context)
        let result = await cardProvider.confirmIntentWithConsent(consentId, requiresCVC: requiresCVC)
        logPaymentComplete(methodName: AWXCardKey, status: result.status, error: result.error)
        return result
    }
    
    /// Initiates a schema-based payment transaction.
    /// This method processes a payment with schema-based payment methods such as digital wallets or bank transfers.
    /// You should collect all information from your user before calling this api
    /// - Parameters:
    ///   - name: The name of the payment method, as defined by the payment platform.
    ///   - additionalInfo: A dictionary containing any additional data required for processing the payment.
    func confirmRedirectPayment(with name: String, additionalInfo: [String: String]?) async -> AirwallexPaymentResult {
        let redirectAction = providerFactory.redirectProvider(context: context)
        let result = await redirectAction.confirmPaymentIntent(with: name, additionalInfo: additionalInfo)
        logPaymentComplete(methodName: name, status: result.status, error: result.error)
        return result
    }
    
    /// Initiates a schema-based payment transaction.
    /// This method processes a payment with schema-based payment methods such as digital wallets or bank transfers.
    /// You should collect all information from your user before calling this api
    /// - Parameters:
    ///   - paymentMethod: The payment method details, pre-validated with all required information.
    func confirmRedirectPayment(with paymentMethod: AWXPaymentMethod) async -> AirwallexPaymentResult {
        let redirectAction = providerFactory.redirectProvider(context: context)
        let result = await redirectAction.confirmPaymentIntent(with: paymentMethod)
        logPaymentComplete(methodName: paymentMethod.type, status: result.status, error: result.error)
        return result
    }
    
    func handleFailure(_ error: Error) {
        let error = ValidationError.invalidPayment(underlyingError: error)
        debugLog("\(error)")
        AnalyticsLogger.log(error: error)
    }
}

private extension PaymentSessionHandler {

    func logPaymentLaunched(_ methodName: String, extraInfo: [AnalyticEvent.Fields: Any]? = nil) {
        // bind logger.session here for low-level API integration
        AnalyticsLogger.bindSession(
            session: session,
            extraInfo: [
                .launchType: launchSubtype,
                .paymentMethod: methodName
            ]
        )

        // event for payment launch - api integration
        AnalyticsLogger.log(
            action: .paymentLaunched,
            extraInfo: extraInfo
        )
    }

    func logPaymentComplete(methodName: String, status: AirwallexPaymentStatus, error: (any Error)?) {
        var extraInfo: [AnalyticEvent.Fields: String] = [
            .paymentMethod: methodName
        ]
        switch status {
        case .success:
            AnalyticsLogger.log(action: .paymentSuccess, extraInfo: extraInfo)
        case .cancel:
            AnalyticsLogger.log(action: .paymentCanceled, extraInfo: extraInfo)
        case .failure:
            if let message = error?.localizedDescription {
                extraInfo[.message] = message
            }
            AnalyticsLogger.log(action: .paymentFailed, extraInfo: extraInfo)
        case .inProgress:
            AnalyticsLogger.log(action: .paymentInProgress, extraInfo: extraInfo)
        }
    }
}
