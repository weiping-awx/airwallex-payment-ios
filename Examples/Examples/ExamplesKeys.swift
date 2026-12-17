//
//  ExamplesKeys.swift
//  Examples
//
//  Created by Weiping Li on 2025/2/12.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import Airwallex
import Foundation

struct ExamplesKeys {
    static let storagePrefix = "airwallexExamples-"

    @RawRepresentableStorage("environment", defaultValue: SDKMode.preview)
    static var environment: SDKMode
    
    @RawRepresentableStorage("checkoutMode", defaultValue: CheckoutMode.oneOff)
    static var checkoutMode: CheckoutMode
    
    @Storage("nextTriggerByType", defaultValue: NextTriggerBy.customer.rawValue)
    private static var nextTriggerByTypeRawValue: String

    static var nextTriggerByType: NextTriggerBy {
        get { nextTriggerByTypeRawValue == NextTriggerBy.merchant.rawValue ? .merchant : .customer }
        set { nextTriggerByTypeRawValue = newValue.rawValue }
    }
    
    @Storage("requiresName", defaultValue: false)
    static var requiresName: Bool
    
    @Storage("requiresEmail", defaultValue: false)
    static var requiresEmail: Bool
    
    @Storage("requiresPhone", defaultValue: false)
    static var requiresPhone: Bool
    
    @Storage("requiresAddress", defaultValue: true)
    static var requiresAddress: Bool
    
    @Storage("requiresCountryCode", defaultValue: false)
    static var requiresCountryCode: Bool
    
    @Storage("force3DS", defaultValue: false)
    static var force3DS: Bool
    
    @Storage("autoCapture", defaultValue: false)
    static var autoCapture: Bool
    
    @OptionalStorage("customerId", byEnvironment: true)
    static var customerId: String?
    
    @OptionalStorage("apiKey", byEnvironment: true)
    static var apiKey: String?
    
    @OptionalStorage("clientId", byEnvironment: true)
    static var clientId: String?
    
    @Storage("amount", defaultValue: "")
    static var amount: String
    
    @Storage("currency", defaultValue: "")
    static var currency: String
    
    @Storage("countryCode", defaultValue: "")
    static var countryCode: String
    
    @Storage("returnUrl", defaultValue: "")
    static var returnUrl: String
    
    @RawRepresentableStorage("paymentLayout", defaultValue: PaymentSheet.Layout.tab)
    static var paymentLayout: PaymentSheet.Layout

    @Storage("expressCheckout", defaultValue: true)
    static var expressCheckout: Bool

    @Storage("useCheckoutSession", defaultValue: false)
    static var useCheckoutSession: Bool

    @RawRepresentableStorage("checkoutSessionMode", defaultValue: CheckoutSessionMode.payment)
    static var checkoutSessionMode: CheckoutSessionMode

    @RawRepresentableStorage("methodSaveMode", defaultValue: MethodSaveMode.omitted)
    static var methodSaveMode: MethodSaveMode

    @OptionalStorage("checkoutSubmitType")
    private static var checkoutSubmitTypeRawValue: String?

    static var checkoutSubmitType: SubmitType? {
        get {
            guard let rawValue = checkoutSubmitTypeRawValue else { return nil }
            return checkoutSubmitTypeOptions.first { $0.rawValue == rawValue }
        }
        set {
            checkoutSubmitTypeRawValue = newValue?.rawValue
        }
    }

    static let checkoutSubmitTypeOptions: [SubmitType] = [
        .pay, .book, .subscribe, .save
    ]

    @OptionalStorage("accountId", byEnvironment: true)
    static var accountId: String?

    @OptionalStorage("customerName")
    static var customerName: String?

    @OptionalStorage("customerPhone")
    static var customerPhone: String?

    @OptionalStorage("customerEmail")
    static var customerEmail: String?

    @OptionalStorage("airwallex_sdk_lang")
    static var sdkLang: String?

    static let sdkLanguageOptions: [String] = [
        "de", "en", "es", "fr", "ja", "ko", "pt-BR", "pt-PT", "ru", "th", "zh-Hans", "zh-Hant"
    ]

    static var allSettings: AllSettings {
        AllSettings(
            environment: ExamplesKeys.environment,
            nextTriggerByType: ExamplesKeys.nextTriggerByType,
            requiresName: ExamplesKeys.requiresName,
            requiresEmail: ExamplesKeys.requiresEmail,
            requiresPhone: ExamplesKeys.requiresPhone,
            requiresAddress: ExamplesKeys.requiresAddress,
            requiresCountryCode: ExamplesKeys.requiresCountryCode,
            force3DS: ExamplesKeys.force3DS,
            autoCapture: ExamplesKeys.autoCapture,
            customerId: ExamplesKeys.customerId,
            apiKey: ExamplesKeys.apiKey,
            clientId: ExamplesKeys.clientId,
            amount: ExamplesKeys.amount,
            currency: ExamplesKeys.currency,
            countryCode: ExamplesKeys.countryCode,
            returnUrl: ExamplesKeys.returnUrl,
            paymentLayout: ExamplesKeys.paymentLayout,
            expressCheckout: ExamplesKeys.expressCheckout,
            useCheckoutSession: ExamplesKeys.useCheckoutSession,
            checkoutSessionMode: ExamplesKeys.checkoutSessionMode,
            methodSaveMode: ExamplesKeys.methodSaveMode,
            checkoutSubmitType: ExamplesKeys.checkoutSubmitType,
            accountId: ExamplesKeys.accountId,
            customerName: ExamplesKeys.customerName,
            customerPhone: ExamplesKeys.customerPhone,
            customerEmail: ExamplesKeys.customerEmail,
            sdkLang: ExamplesKeys.sdkLang
        )
    }

    static func save(_ settings: AllSettings) throws {
        let countryCode = settings.countryCode.trimmingCharacters(in: .whitespacesAndNewlines)
        let currency = settings.currency.trimmingCharacters(in: .whitespacesAndNewlines)
        let apiKey = settings.apiKey?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        let clientId = settings.clientId?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        let accountId = settings.accountId?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        let customerId = settings.customerId?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        let customerName = settings.customerName?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        let customerPhone = settings.customerPhone?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        let customerEmail = settings.customerEmail?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty

        if settings.useCheckoutSession {
            if !countryCode.isEmpty, !NSLocale.isoCountryCodes.contains(countryCode) {
                throw NSError.airwallexError(localizedMessage: "invalid country code \(countryCode)")
            }
        } else {
            guard NSLocale.isoCountryCodes.contains(countryCode) else {
                throw NSError.airwallexError(localizedMessage: "invalid country code \(countryCode)")
            }
        }

        guard NSLocale.isoCurrencyCodes.contains(currency) else {
            throw NSError.airwallexError(localizedMessage: "invalid currency code \(currency)")
        }

        guard apiKey != nil else {
            throw NSError.airwallexError(localizedMessage: "API key is required.")
        }
        guard clientId != nil else {
            throw NSError.airwallexError(localizedMessage: "Client ID is required.")
        }

        if settings.useCheckoutSession {
            guard accountId != nil else {
                throw NSError.airwallexError(localizedMessage: "Account ID is required for Checkout Session.")
            }

            let hasCustomerInfo = customerName != nil || customerPhone != nil || customerEmail != nil
            switch settings.checkoutSessionMode {
            case .setup:
                guard customerId != nil else {
                    throw NSError.airwallexError(localizedMessage: "Customer ID is required for SETUP mode.")
                }
            case .payment:
                guard let amountDecimal = Decimal(string: settings.amount), amountDecimal > 0 else {
                    throw NSError.airwallexError(localizedMessage: "A valid amount greater than 0 is required for PAYMENT mode.")
                }
                if customerId == nil, !hasCustomerInfo, settings.methodSaveMode != .disabled, settings.methodSaveMode != .omitted {
                    throw NSError.airwallexError(
                        localizedMessage: "Guest checkout requires payment method save to be DISABLED or Default (Omitted). Enter a Customer ID or prefill customer info (name, phone, or email) so Checkout Session can automatically create a customer."
                    )
                }
            }
        }

        ExamplesKeys.environment = settings.environment
        ExamplesKeys.nextTriggerByType = settings.nextTriggerByType
        ExamplesKeys.requiresName = settings.requiresName
        ExamplesKeys.requiresEmail = settings.requiresEmail
        ExamplesKeys.requiresPhone = settings.requiresPhone
        ExamplesKeys.requiresAddress = settings.requiresAddress
        ExamplesKeys.requiresCountryCode = settings.requiresCountryCode
        ExamplesKeys.force3DS = settings.force3DS
        ExamplesKeys.autoCapture = settings.autoCapture
        ExamplesKeys.customerId = customerId
        ExamplesKeys.apiKey = apiKey
        ExamplesKeys.clientId = clientId
        ExamplesKeys.accountId = accountId
        ExamplesKeys.amount = settings.amount
        ExamplesKeys.currency = currency
        ExamplesKeys.countryCode = countryCode
        ExamplesKeys.returnUrl = settings.returnUrl
        ExamplesKeys.paymentLayout = settings.paymentLayout
        ExamplesKeys.expressCheckout = settings.expressCheckout
        ExamplesKeys.useCheckoutSession = settings.useCheckoutSession
        ExamplesKeys.checkoutSessionMode = settings.checkoutSessionMode
        ExamplesKeys.methodSaveMode = settings.methodSaveMode
        ExamplesKeys.checkoutSubmitType = settings.checkoutSubmitType
        ExamplesKeys.customerName = customerName
        ExamplesKeys.customerPhone = customerPhone
        ExamplesKeys.customerEmail = customerEmail
        ExamplesKeys.sdkLang = settings.sdkLang
    }
    
    class AllSettings: CustomStringConvertible {
        var environment: SDKMode
        var nextTriggerByType: NextTriggerBy
        var requiresName: Bool
        var requiresEmail: Bool
        var requiresPhone: Bool
        var requiresAddress: Bool
        var requiresCountryCode: Bool
        var force3DS: Bool
        var autoCapture: Bool
        var customerId: String?
        
        var apiKey: String?
        var clientId: String?
        var amount: String
        var currency: String
        var countryCode: String
        var returnUrl: String
        
        var paymentLayout: PaymentSheet.Layout
        var expressCheckout: Bool
        var useCheckoutSession: Bool
        var checkoutSessionMode: CheckoutSessionMode
        var methodSaveMode: MethodSaveMode
        var checkoutSubmitType: SubmitType?
        var accountId: String?
        var customerName: String?
        var customerPhone: String?
        var customerEmail: String?
        var sdkLang: String?

        init(
            environment: SDKMode,
            nextTriggerByType: NextTriggerBy,
            requiresName: Bool,
            requiresEmail: Bool,
            requiresPhone: Bool,
            requiresAddress: Bool,
            requiresCountryCode: Bool,
            force3DS: Bool,
            autoCapture: Bool,
            customerId: String? = nil,
            apiKey: String? = nil,
            clientId: String? = nil,
            amount: String,
            currency: String,
            countryCode: String,
            returnUrl: String,
            paymentLayout: PaymentSheet.Layout,
            expressCheckout: Bool,
            useCheckoutSession: Bool = false,
            checkoutSessionMode: CheckoutSessionMode = .payment,
            methodSaveMode: MethodSaveMode = .omitted,
            checkoutSubmitType: SubmitType? = nil,
            accountId: String? = nil,
            customerName: String? = nil,
            customerPhone: String? = nil,
            customerEmail: String? = nil,
            sdkLang: String? = nil
        ) {
            self.environment = environment
            self.nextTriggerByType = nextTriggerByType
            self.requiresName = requiresName
            self.requiresEmail = requiresEmail
            self.requiresPhone = requiresPhone
            self.requiresAddress = requiresAddress
            self.requiresCountryCode = requiresCountryCode
            self.force3DS = force3DS
            self.autoCapture = autoCapture
            self.customerId = customerId
            self.apiKey = apiKey
            self.clientId = clientId
            self.amount = amount
            self.currency = currency
            self.countryCode = countryCode
            self.returnUrl = returnUrl
            self.paymentLayout = paymentLayout
            self.expressCheckout = expressCheckout
            self.useCheckoutSession = useCheckoutSession
            self.checkoutSessionMode = checkoutSessionMode
            self.methodSaveMode = methodSaveMode
            self.checkoutSubmitType = checkoutSubmitType
            self.accountId = accountId
            self.customerName = customerName
            self.customerPhone = customerPhone
            self.customerEmail = customerEmail
            self.sdkLang = sdkLang
        }
        
        var description: String {
                """
                🌍 AllSettings:
                ├── Environment: \(environment.displayName)
                ├── Next Trigger Type: \(nextTriggerByType.displayName)
                ├── Requires Name: \(requiresName)
                ├── Requires Email: \(requiresEmail)
                ├── Requires Phone: \(requiresPhone)
                ├── Requires Address: \(requiresAddress)
                ├── Requires Country Code: \(requiresCountryCode)
                ├── Force 3DS: \(force3DS)
                ├── Auto Capture: \(autoCapture)
                ├── Customer ID: \(customerId ?? "N/A")
                ├── API Key: \(apiKey ?? "N/A")
                ├── Client ID: \(clientId ?? "N/A")
                ├── Account ID: \(accountId ?? "N/A")
                ├── Amount: \(amount) \(currency)
                ├── Country Code: \(countryCode)
                ├── Return URL: \(returnUrl)
                ├── Payment Layout: \(paymentLayout)
                ├── Express Checkout: \(expressCheckout)
                ├── Use Checkout Session: \(useCheckoutSession)
                ├── Checkout Session Mode: \(checkoutSessionMode.rawValue)
                ├── Method Save Mode: \(methodSaveMode.rawValue)
                ├── Submit Type: \(checkoutSubmitType?.rawValue ?? "Default (Omitted)")
                ├── Customer Name: \(customerName ?? "N/A")
                ├── Customer Phone: \(customerPhone ?? "N/A")
                ├── Customer Email: \(customerEmail ?? "N/A")
                ├── SDK Language: \(sdkLang ?? "Default")
                """
        }
    }
    
    private struct DefaultKeys: Decodable {
        let apiKey: String?
        let clientId: String?
        let amount: String
        let currency: String
        let countryCode: String
        let returnUrl: String
    }

    static var uiTestingAPIKey: String? {
        guard ProcessInfo.processInfo.environment[UITestingEnvironmentVariable.isUITesting] == "1" else {
            return nil
        }
        return ProcessInfo.processInfo.environment[UITestingEnvironmentVariable.apiKey]?.nilIfEmpty
    }

    static var uiTestingClientId: String? {
        guard ProcessInfo.processInfo.environment[UITestingEnvironmentVariable.isUITesting] == "1" else {
            return nil
        }
        return ProcessInfo.processInfo.environment[UITestingEnvironmentVariable.clientID]?.nilIfEmpty
    }

    /// call at launch
    static func loadDefaultKeysIfNilOrEmpty() {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        if let url = Bundle.main.url(forResource: "Keys", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let keys = try? decoder.decode(DefaultKeys.self, from: data) {
            if apiKey?.nilIfEmpty == nil { apiKey = keys.apiKey }
            if clientId?.nilIfEmpty == nil { clientId = keys.clientId }
            if amount.isEmpty { amount = keys.amount }
            if currency.isEmpty { currency = keys.currency }
            if countryCode.isEmpty { countryCode = keys.countryCode }
            if returnUrl.isEmpty { returnUrl = keys.returnUrl }
        }

        if let testingAPIKey = uiTestingAPIKey {
            apiKey = testingAPIKey
        }
        if let testingClientId = uiTestingClientId {
            clientId = testingClientId
        }
    }
    
    static func reset() {
        let dict = UserDefaults.standard.dictionaryRepresentation()
        for key in dict.keys where key.hasPrefix(ExamplesKeys.storagePrefix) {
            UserDefaults.standard.removeObject(forKey: key)
        }
        loadDefaultKeysIfNilOrEmpty()
    }
    
    static func readValue<T>(_ name: String, environment: SDKMode = environment) -> T? {
        let key = ExamplesKeys.storagePrefix + name + "-\(environment.rawValue)"
        return UserDefaults.standard.object(forKey: key) as? T
    }
    
    static func readValue<T: RawRepresentable>(_ name: String, environment: SDKMode = environment) -> T? {
        let key = ExamplesKeys.storagePrefix + name + "-\(environment.rawValue)"
        guard let value = UserDefaults.standard.object(forKey: key) as? T.RawValue else { return nil }
        return T(rawValue: value)
    }
}

@propertyWrapper
struct RawRepresentableStorage<T: RawRepresentable> {
    private let name: String
    private let byEnvironment: Bool
    private let defaultValue: T
    private let prefix: String

    init(_ name: String,
         defaultValue: T,
         byEnvironment: Bool = false,
         prefix: String = ExamplesKeys.storagePrefix) {
        self.name = name
        self.byEnvironment = byEnvironment
        self.defaultValue = defaultValue
        self.prefix = prefix
    }

    private var cacheKey: String {
        var key = prefix + name
        if byEnvironment {
            key += "-\(ExamplesKeys.environment.rawValue)"
        }
        return key
    }

    var wrappedValue: T {
        get {
            guard let value = UserDefaults.standard.object(forKey: cacheKey) as? T.RawValue else {
                return defaultValue
            }
            return T(rawValue: value) ?? defaultValue
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: cacheKey)
        }
    }
}

@propertyWrapper
struct OptionalStorage<T> {
    private let name: String
    private let byEnvironment: Bool
    private let prefix: String

    init(_ name: String,
         byEnvironment: Bool = false,
         prefix: String = ExamplesKeys.storagePrefix) {
        self.name = name
        self.byEnvironment = byEnvironment
        self.prefix = prefix
    }

    private var cacheKey: String {
        var key = prefix + name
        if byEnvironment {
            key += "-\(ExamplesKeys.environment.rawValue)"
        }
        return key
    }

    var wrappedValue: T? {
        get {
            UserDefaults.standard.object(forKey: cacheKey) as? T
        }
        set {
            UserDefaults.standard.set(newValue, forKey: cacheKey)
        }
    }
}

@propertyWrapper
struct Storage<T> {
    private let name: String
    private let byEnvironment: Bool
    private let defaultValue: T
    private let prefix: String

    init(_ name: String,
         defaultValue: T,
         byEnvironment: Bool = false,
         prefix: String = ExamplesKeys.storagePrefix) {
        self.name = name
        self.byEnvironment = byEnvironment
        self.defaultValue = defaultValue
        self.prefix = prefix
    }

    private var cacheKey: String {
        var key = prefix + name
        if byEnvironment {
            key += "-\(ExamplesKeys.environment.rawValue)"
        }
        return key
    }

    var wrappedValue: T {
        get {
            (UserDefaults.standard.object(forKey: cacheKey) as? T) ?? defaultValue
        }
        set {
            UserDefaults.standard.set(newValue, forKey: cacheKey)
        }
    }
}

extension ExamplesKeys {
    /// Applies the selected environment before the first checkout. Later calls leave it unchanged.
    static func configureSDKEnvironment() {
        do {
            try PaymentContext.configure(mode: environment)
        } catch where error.code == .alreadyInitialized {
        } catch {
        }
    }
}
