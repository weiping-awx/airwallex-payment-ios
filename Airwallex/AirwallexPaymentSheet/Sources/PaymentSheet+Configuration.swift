//
//  PaymentSheet+Configuration.swift
//  AirwallexPaymentSheet
//
//  Created by Weiping Li on 2025/4/17.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import PassKit
import UIKit
#if canImport(AirwallexPayment)
import AirwallexCore
import AirwallexPayment
#endif

extension PaymentSheet {
    public enum LaunchStyle: Int {
        case push
        case present
    }

    /// Defines the layout style for payment method selection.
    public enum Layout: Int, CaseIterable {
        /// Display payment methods in an expandable accordion layout.
        case accordion
        /// Display payment methods in a tabbed layout.
        case tab

        public var displayName: String {
            switch self {
            case .accordion:
                "accordion"
            case .tab:
                "tab"
            }
        }
    }

    public enum LaunchError: ErrorLoggable {
        case invalidCardBrand(String)
        case invalidViewHierarchy(String)
        case invalidMethodFilter(String)
        case invalidSession(underlyingError: Error)
        case alreadyPresented

        public static var errorDomain: String {
            AWXSDKErrorDomain
        }

        public var errorUserInfo: [String: Any] {
            [NSLocalizedDescriptionKey: errorDescription]
        }

        var errorDescription: String {
            switch self {
            case .invalidCardBrand(let message):
                return "Invalid card brand: \(message)"
            case .invalidViewHierarchy(let message):
                return "Invalid view hierarchy: \(message)"
            case .invalidMethodFilter(let message):
                return "Invalid method filter: \(message)"
            case .invalidSession(underlyingError: let error):
                return "Invalid session: \(error.localizedDescription)"
            case .alreadyPresented:
                return "PaymentSheet has already been presented."
            }
        }

        public var eventName: String {
            "ui_launch_error"
        }

        public var eventType: String? {
            "payment_validation_failure"
        }
    }

    /// The type of payment flow to display.
    public enum ElementType {
        /// Display all available payment methods (default).
        case paymentSheet
        /// Display the card payment element only (for adding new cards).
        case addCard
        /// Display a single payment method.
        /// Requires `paymentMethodName` to be set on the configuration.
        case component
    }

    /// Configuration for `PaymentSheet` and `PaymentElement`.
    public struct Configuration {
        /// Configuration for the Apple Pay button appearance and behavior.
        public struct ApplePayButton {
            public init() {}

            /// Whether to prioritize Apple Pay by showing it prominently at the top.
            ///
            /// When `true` (default), Apple Pay is displayed as a separate button at the top.
            /// When `false`, Apple Pay is grouped with other payment methods.
            /// This applies to `PaymentElement`. `PaymentSheet.present` ignores it.
            public var showsAsPrimaryButton: Bool = true

            /// Custom button type for the Apple Pay button.
            /// When `nil` (default), the SDK selects `.plain` for one-off payments and `.subscribe` for recurring.
            public var buttonType: PKPaymentButtonType?

            /// Whether to disable card art on the Apple Pay button.
            /// Only applies on iOS 26+. Default is `true`.
            public var disableCardArt: Bool = true
        }

        /// Configuration for the checkout button title.
        public struct CheckoutButton {
            public init() {}

            /// Custom title for the checkout button.
            /// When `nil` (default), the SDK selects "Pay" for one-off payments and "Confirm" for recurring.
            public var title: String?
        }

        /// Appearance configuration for customizing the visual style.
        public struct Appearance {
            public init() {}

            /// The primary brand color used throughout the payment UI.
            ///
            /// Defaults to the SDK's built-in theme color.
            public var tintColor: UIColor = .awxColor(.theme)
        }

        public init() {}

        /// The type of payment flow to display.
        public var elementType: ElementType = .paymentSheet

        /// The payment method name to display when `elementType` is `.component`.
        ///
        /// Required for `.component`. When it is missing or empty, the flow falls back to `.paymentSheet`.
        public var paymentMethodName: String?

        /// Layout style for payment sections.
        ///
        /// Only applies when `elementType` is `.paymentSheet`.
        /// `.addCard` always uses `.tab`.
        public var layout: Layout {
            get {
                if elementType == .addCard {
                    return .tab
                } else {
                    return _layout
                }
            }
            set {
                _layout = newValue
            }
        }

        /// Configuration for the Apple Pay button.
        public var applePayButton = ApplePayButton()

        /// Configuration for the checkout button title.
        public var checkoutButton = CheckoutButton()

        /// Appearance configuration for customizing the visual style.
        public var appearance = Appearance()

        /// Supported card brands.
        ///
        /// Applies when `elementType` is `.addCard`, and when `elementType` is `.component` with `paymentMethodName` `"card"`.
        /// Defaults to all available card brands.
        public var supportedCardBrands: [AWXCardBrand] = AWXCardBrand.allAvailable

        /// Whether the save-card toggle starts selected.
        ///
        /// Only applies when a customer is present and the payment is one-off. Default is `true`.
        public var autoSaveCardForFuturePayments: Bool = true

        /// Billing fields the card form collects. Default is `.name`.
        public var requiredBillingContactFields: RequiredBillingContactFields = .name

        /// Payment method names to show, in this order.
        ///
        /// Names that are not available on the account are ignored. `nil` shows every available method.
        public var paymentMethods: [String]?

        /// Whether to hide saved cards. Default is `false`.
        public var hidePaymentConsents: Bool = false

        /// Element type after applying the `.component` fallback.
        var resolvedElementType: ElementType {
            switch elementType {
            case .paymentSheet, .addCard:
                return elementType
            case .component:
                guard let name = paymentMethodName?.trimmed, !name.isEmpty else {
                    return .paymentSheet
                }
                return .component
            }
        }

        private var _layout: Layout = .tab
    }

    /// Local UI settings for a checkout session.
    ///
    /// Card brands, billing fields, and the method list come from the checkout response.
    /// Apple Pay request options stay on `session.applePayOptions`.
    public struct CheckoutConfiguration {
        public init() {}

        /// Configuration for the Apple Pay button.
        public var applePayButton = Configuration.ApplePayButton()

        /// Configuration for the checkout button title.
        public var checkoutButton = Configuration.CheckoutButton()

        /// Appearance configuration for customizing the visual style.
        public var appearance = Configuration.Appearance()

        /// Whether the save-card toggle starts selected when the checkout session asks the shopper.
        ///
        /// Used only when `paymentMethodSave.mode` is `COLLECT_CONSENT`. Default is `true`.
        public var autoSaveCardForFuturePayments: Bool = true

        /// Whether to hide saved cards. Default is `false`.
        public var hidePaymentConsents: Bool = false

        /// Local settings only. Response fields are filled by `makeSheetConfiguration(from:)`.
        func makeShellConfiguration() -> Configuration {
            var sheet = Configuration()
            sheet.applePayButton = applePayButton
            sheet.checkoutButton = checkoutButton
            sheet.appearance = appearance
            sheet.autoSaveCardForFuturePayments = autoSaveCardForFuturePayments
            sheet.hidePaymentConsents = hidePaymentConsents
            sheet.elementType = .paymentSheet
            return sheet
        }

        func makeSheetConfiguration(from response: CheckoutSessionResponse) -> Configuration {
            var sheet = Configuration()
            if let style = response.uiOptions?.layout?.paymentMethods {
                switch style {
                case .accordion:
                    sheet.layout = .accordion
                case .tab, .unknown:
                    sheet.layout = .tab
                }
            }
            sheet.applePayButton = applePayButton
            sheet.checkoutButton = checkoutButton
            sheet.appearance = appearance
            sheet.autoSaveCardForFuturePayments = autoSaveCardForFuturePayments
            sheet.hidePaymentConsents = hidePaymentConsents
            sheet.supportedCardBrands = Self.cardBrands(from: response)
            sheet.requiredBillingContactFields = Self.billingFields(from: response.dataCollection)
            sheet.paymentMethods = response.availablePaymentMethods?.map(\.name)
            sheet.elementType = .paymentSheet
            return sheet
        }

        private static func cardBrands(from response: CheckoutSessionResponse) -> [AWXCardBrand] {
            let merchantNetworks = response.configuration.paymentOptions?.supportedCardNetworks
            let cardSchemes = response.availablePaymentMethods?
                .first { $0.name.caseInsensitiveCompare(PaymentMethodKeys.card) == .orderedSame }?
                .cardSchemes
            let names: [String]
            if let merchantNetworks, !merchantNetworks.isEmpty {
                names = merchantNetworks
            } else if let cardSchemes, !cardSchemes.isEmpty {
                names = cardSchemes
            } else {
                return []
            }

            let knownBrands = Dictionary(
                uniqueKeysWithValues: AWXCardBrand.allAvailable.map { ($0.rawValue.lowercased(), $0) }
            )
            var brands = [AWXCardBrand]()
            var seen = Set<String>()
            for name in names {
                let key = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                guard let brand = knownBrands[key], seen.insert(key).inserted else { continue }
                brands.append(brand)
            }
            return brands
        }

        private static func billingFields(
            from collection: CheckoutSessionResponse.DataCollection
        ) -> RequiredBillingContactFields {
            var fields = RequiredBillingContactFields()
            if collection.name {
                fields.insert(.name)
            }
            if collection.email {
                fields.insert(.email)
            }
            if collection.phoneNumber {
                fields.insert(.phone)
            }
            if collection.billingAddress {
                fields.insert(.address)
                fields.insert(.countryCode)
            }
            return fields
        }
    }
}
