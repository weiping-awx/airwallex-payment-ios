//
//  SettingsViewController.swift
//  Examples
//
//  Created by Weiping Li on 2025/1/23.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import Airwallex
import UIKit

class SettingsViewController: UIViewController {

    private lazy var topView: TopView = {
        let view = TopView()
        view.translatesAutoresizingMaskIntoConstraints = false
        let viewModel = TopViewModel(
            title: "Settings",
            actionTitle: "Reset",
            actionHandler: { [weak self] in
                self?.onResetButtonTapped()
            }
        )
        view.setup(viewModel)
        return view
    }()

    private lazy var scrollView: UIScrollView = {
        let view = UIScrollView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.keyboardDismissMode = .onDrag
        return view
    }()

    private lazy var stack: UIStackView = {
        let view = UIStackView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.spacing = 24
        view.axis = .vertical
        return view
    }()

    private lazy var saveButton: UIButton = {
        let view = AWXButton(style: .primary, title: "Save")
        view.translatesAutoresizingMaskIntoConstraints = false
        view.addTarget(self, action: #selector(onSaveButtonTapped), for: .touchUpInside)
        return view
    }()

    private lazy var bottomView: UIView = {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.layer.borderColor = .awxCGColor(.borderDecorative)
        view.layer.borderWidth = 1
        return view
    }()

    private lazy var optionForEnvironment = Self.makeOption(
        accessibilityIdentifier: AccessibilityIdentifiers.SettingsScreen.optionButtonForEnvironment
    )
    private lazy var switchForCheckoutSession = Self.makeSwitch(
        accessibilityIdentifier: AccessibilityIdentifiers.SettingsScreen.toggleForCheckoutSession
    )
    private lazy var optionForCheckoutSessionMode = Self.makeOption(
        accessibilityIdentifier: AccessibilityIdentifiers.SettingsScreen.optionButtonForCheckoutSessionMode
    )
    private lazy var optionForMethodSaveMode = Self.makeOption(
        accessibilityIdentifier: AccessibilityIdentifiers.SettingsScreen.optionButtonForMethodSaveMode
    )
    private lazy var optionForNextTrigger = Self.makeOption(
        accessibilityIdentifier: AccessibilityIdentifiers.SettingsScreen.optionButtonForNextTriggerBy
    )
    private lazy var optionForPaymentLayout = Self.makeOption(
        accessibilityIdentifier: AccessibilityIdentifiers.SettingsScreen.optionButtonForLayout
    )
    private lazy var optionForSubmitType = Self.makeOption(
        accessibilityIdentifier: AccessibilityIdentifiers.SettingsScreen.optionButtonForSubmitType
    )
    private lazy var optionForLanguage = Self.makeOption(
        accessibilityIdentifier: AccessibilityIdentifiers.SettingsScreen.optionButtonForLanguage
    )
    private lazy var switchForForce3DS = Self.makeSwitch(
        accessibilityIdentifier: AccessibilityIdentifiers.SettingsScreen.toggleFor3DS
    )
    private lazy var switchForAutoCapture = Self.makeSwitch()
    private lazy var switchForExpressCheckout = Self.makeSwitch(
        accessibilityIdentifier: AccessibilityIdentifiers.SettingsScreen.toggleForExpressCheckout
    )

    private lazy var requiredBillingFieldsEntry: ConfigEntryView = {
        let view = ConfigEntryView()
        let viewModel = ConfigEntryViewModel(
            text: "Required billing fields"
        ) { [weak self] in
            guard let self else { return }
            let vc = BillingFieldsSettingViewController(settings: self.settings)
            self.navigationController?.pushViewController(vc, animated: true)
        }
        view.setup(viewModel)
        return view
    }()

    private lazy var fieldForCustomerId: ConfigTextField = {
        let view = Self.makeTextField(
            accessibilityIdentifier: AccessibilityIdentifiers.SettingsScreen.textFieldForCustomerID
        )
        let button = customerIdActionButton
        button.sizeToFit()
        view.textField.rightView = button
        view.textField.rightViewMode = .always
        return view
    }()

    private lazy var customerIdActionButton: UIButton = {
        let view = UIButton(type: .custom)
        view.translatesAutoresizingMaskIntoConstraints = false
        view.adjustsImageWhenHighlighted = false
        view.setTitleColor(.awxColor(.iconLink), for: .normal)
        view.titleLabel?.font = .awxFont(.body1, weight: .medium)
        view.contentEdgeInsets = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        view.addTarget(self, action: #selector(onCustomerIdActionButtonTapped), for: .touchUpInside)
        view.accessibilityIdentifier = AccessibilityIdentifiers.SettingsScreen.actionButtonForCustomerID
        return view
    }()

    private lazy var fieldForCustomerName = Self.makeTextField(
        accessibilityIdentifier: AccessibilityIdentifiers.SettingsScreen.textFieldForCustomerName
    )
    private lazy var fieldForCustomerPhone = Self.makeTextField(
        accessibilityIdentifier: AccessibilityIdentifiers.SettingsScreen.textFieldForCustomerPhone,
        keyboardType: .phonePad
    )
    private lazy var fieldForCustomerEmail = Self.makeTextField(
        accessibilityIdentifier: AccessibilityIdentifiers.SettingsScreen.textFieldForCustomerEmail,
        keyboardType: .emailAddress
    )

    private lazy var customerDetailsStack: UIStackView = {
        let view = UIStackView(arrangedSubviews: [
            fieldForCustomerName,
            fieldForCustomerPhone,
            fieldForCustomerEmail
        ])
        view.translatesAutoresizingMaskIntoConstraints = false
        view.axis = .vertical
        view.spacing = 24
        return view
    }()

    private lazy var fieldForAPIKey = Self.makeTextField()
    private lazy var fieldForClientID = Self.makeTextField()
    private lazy var fieldForAccountId = Self.makeTextField(
        accessibilityIdentifier: AccessibilityIdentifiers.SettingsScreen.textFieldForAccountID
    )
    private lazy var fieldForAmount = Self.makeTextField(keyboardType: .decimalPad)
    private lazy var fieldForCurrency = Self.makeTextField(
        keyboardType: .asciiCapable,
        autocapitalizationType: .allCharacters
    )
    private lazy var fieldForCountryCode = Self.makeTextField(
        keyboardType: .asciiCapable,
        autocapitalizationType: .allCharacters
    )
    private lazy var fieldForReturnURL = Self.makeTextField()

    private lazy var regionLabel: UILabel = {
        let view = UILabel()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.font = .awxFont(.caption1)
        view.textColor = .awxColor(.textPlaceholder)
        view.text = "WeChat Region: HK"
        return view
    }()

    private lazy var versionLabel: UILabel = {
        let view = UILabel()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.font = .awxFont(.caption1)
        view.textColor = .awxColor(.textPlaceholder)
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as! String
        let build = Bundle.main.object(forInfoDictionaryKey: kCFBundleVersionKey as String) as! String
        view.text = "App Version: v\(version) (\(build))"
        view.accessibilityLabel = AccessibilityIdentifiers.SettingsScreen.versionLabel
        view.isUserInteractionEnabled = true

        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(onVersionLabelTapped))
        view.addGestureRecognizer(tapGesture)
        return view
    }()

    private lazy var keyboardHandler = KeyboardHandler()
    private lazy var settings = ExamplesKeys.allSettings

    override func viewDidLoad() {
        super.viewDidLoad()

        setupViews()
        reloadData()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        keyboardHandler.startObserving(scrollView)
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        keyboardHandler.stopObserving()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            bottomView.layer.borderColor = .awxCGColor(.borderDecorative)
        }
    }
}

private struct OptionBinding<T: Equatable> {
    let title: String
    let caption: String?
    let value: T
    let options: [T]
    let display: (T) -> String

    init(
        title: String,
        caption: String? = nil,
        value: T,
        options: [T],
        display: @escaping (T) -> String
    ) {
        self.title = title
        self.caption = caption
        self.value = value
        self.options = options
        self.display = display
    }
}

private extension SettingsViewController {
    static func makeOption(accessibilityIdentifier: String? = nil) -> ConfigActionView {
        let view = ConfigActionView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.accessibilityIdentifier = accessibilityIdentifier
        return view
    }

    static func makeSwitch(accessibilityIdentifier: String? = nil) -> ConfigSwitchView {
        let view = ConfigSwitchView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.optionSwitch.accessibilityIdentifier = accessibilityIdentifier
        return view
    }

    static func makeTextField(
        accessibilityIdentifier: String? = nil,
        keyboardType: UIKeyboardType = .default,
        autocapitalizationType: UITextAutocapitalizationType = .none
    ) -> ConfigTextField {
        let view = ConfigTextField()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.textField.accessibilityIdentifier = accessibilityIdentifier
        view.textField.keyboardType = keyboardType
        view.textField.autocapitalizationType = autocapitalizationType
        return view
    }

    func setupViews() {
        customizeNavigationBackButton()
        view.backgroundColor = .awxColor(.backgroundPrimary)
        view.addSubview(scrollView)
        scrollView.addSubview(stack)
        stack.addArrangedSubview(topView)

        view.addSubview(bottomView)
        bottomView.addSubview(saveButton)

        stack.addArrangedSubview(optionForEnvironment)
        stack.addArrangedSubview(switchForCheckoutSession)
        stack.addArrangedSubview(optionForCheckoutSessionMode)
        stack.addArrangedSubview(optionForMethodSaveMode)
        stack.addArrangedSubview(optionForNextTrigger)
        stack.addArrangedSubview(optionForPaymentLayout)
        stack.addArrangedSubview(optionForSubmitType)

        stack.addArrangedSubview(requiredBillingFieldsEntry)
        stack.addArrangedSubview(switchForForce3DS)
        stack.addArrangedSubview(switchForAutoCapture)
        stack.addArrangedSubview(switchForExpressCheckout)
        stack.addArrangedSubview(fieldForCustomerId)
        stack.addArrangedSubview(customerDetailsStack)

        stack.addArrangedSubview(fieldForAPIKey)
        stack.addArrangedSubview(fieldForClientID)
        stack.addArrangedSubview(fieldForAccountId)
        stack.addArrangedSubview(fieldForAmount)
        stack.addArrangedSubview(fieldForCurrency)
        stack.addArrangedSubview(fieldForCountryCode)
        stack.addArrangedSubview(fieldForReturnURL)
        stack.addArrangedSubview(optionForLanguage)

        stack.addArrangedSubview(regionLabel)
        stack.addArrangedSubview(versionLabel)

        var constraints = [
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),

            stack.topAnchor.constraint(equalTo: scrollView.topAnchor, constant: 6),
            stack.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: -32),
            stack.widthAnchor.constraint(equalTo: scrollView.safeAreaLayoutGuide.widthAnchor, constant: -32),

            bottomView.topAnchor.constraint(equalTo: scrollView.bottomAnchor),
            bottomView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: -1),
            bottomView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: 1),
            bottomView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            saveButton.topAnchor.constraint(equalTo: bottomView.topAnchor, constant: 16),
            saveButton.leadingAnchor.constraint(equalTo: bottomView.safeAreaLayoutGuide.leadingAnchor, constant: 24),
            saveButton.trailingAnchor.constraint(equalTo: bottomView.safeAreaLayoutGuide.trailingAnchor, constant: -24),
            saveButton.bottomAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.bottomAnchor),
            saveButton.heightAnchor.constraint(equalToConstant: 52),
        ]

        let nextButtonBottomConstraint = saveButton.bottomAnchor.constraint(equalTo: bottomView.bottomAnchor, constant: -40)
        nextButtonBottomConstraint.priority = .required - 1
        constraints.append(nextButtonBottomConstraint)

        NSLayoutConstraint.activate(constraints)
    }

    func reloadData() {
        setupOptionForEnvironment()
        setupOptionForPaymentLayout()
        setupOptionForSubmitType()
        setupOptionForLanguage()
        setupSwitches()
        setupCustomerIDGenerator()
        setupFields()
        updateModeDependentUI()
    }

    func bindOption<T: Equatable>(
        _ view: ConfigActionView,
        _ binding: OptionBinding<T>,
        onSelect: @escaping (T) -> Void
    ) {
        let viewModel = ConfigActionViewModel(
            configName: binding.title,
            configValue: binding.display(binding.value),
            caption: binding.caption,
            primaryAction: { [weak self] optionView in
                guard let self else { return }
                self.showOptions(binding.options.map(binding.display), sender: optionView) { index, _ in
                    guard binding.options.indices.contains(index) else { return }
                    let newValue = binding.options[index]
                    guard newValue != binding.value else { return }
                    onSelect(newValue)
                }
            }
        )
        view.setup(viewModel)
    }

    func bindDisabledOption(_ view: ConfigActionView, title: String, value: String) {
        view.setup(
            ConfigActionViewModel(
                configName: title,
                configValue: value,
                primaryAction: nil
            )
        )
    }

    func setupOptionForEnvironment() {
        let env = settings.environment
        var environmentOptions = [SDKMode.production, SDKMode.preview, SDKMode.staging]
#if DEBUG
        if !CommandLine.arguments.contains("-production") {
            environmentOptions.remove(at: 0)
        }
#endif
        bindOption(
            optionForEnvironment,
            OptionBinding(
                title: "Environment",
                caption: "If you switch environment, you will need to restart the app for it to take effect. ",
                value: env,
                options: environmentOptions,
                display: \.displayName
            )
        ) { [weak self] environment in
            guard let self else { return }
            self.settings.environment = environment
            // customerId, credentials, and accountId are stored by environment
            self.settings.customerId = ExamplesKeys.readValue("customerId", environment: environment)
            self.settings.clientId = ExamplesKeys.readValue("clientId", environment: environment)
            self.settings.apiKey = ExamplesKeys.readValue("apiKey", environment: environment)
            self.settings.accountId = ExamplesKeys.readValue("accountId", environment: environment)
            self.reloadData()
        }
    }

    func setupOptionForCheckoutSessionMode() {
        bindOption(
            optionForCheckoutSessionMode,
            OptionBinding(
                title: "Checkout Session Mode",
                value: settings.checkoutSessionMode,
                options: Array(CheckoutSessionMode.allCases),
                display: \.rawValue
            )
        ) { [weak self] mode in
            guard let self else { return }
            self.settings.checkoutSessionMode = mode
            self.setupOptionForCheckoutSessionMode()
            self.setupOptionForMethodSaveMode()
            self.setupOptionForNextTrigger()
            self.updateCustomerDetailsVisibility()
        }
    }

    func setupOptionForMethodSaveMode() {
        if settings.checkoutSessionMode == .setup {
            bindDisabledOption(optionForMethodSaveMode, title: "Method Save Mode", value: "N/A (SETUP)")
            return
        }

        bindOption(
            optionForMethodSaveMode,
            OptionBinding(
                title: "Method Save Mode",
                value: settings.methodSaveMode,
                options: Array(MethodSaveMode.allCases),
                display: \.rawValue
            )
        ) { [weak self] mode in
            guard let self else { return }
            self.settings.methodSaveMode = mode
            self.setupOptionForMethodSaveMode()
            self.setupOptionForNextTrigger()
        }
    }

    func setupOptionForNextTrigger() {
        if settings.useCheckoutSession {
            if settings.checkoutSessionMode == .payment && !settings.methodSaveMode.supportsNextTrigger {
                bindDisabledOption(optionForNextTrigger, title: "Next trigger by", value: "N/A")
                return
            }
        } else if ExamplesKeys.checkoutMode == .oneOff {
            bindDisabledOption(
                optionForNextTrigger,
                title: "Next trigger by",
                value: NextTriggerBy.customer.displayName
            )
            return
        }

        bindOption(
            optionForNextTrigger,
            OptionBinding(
                title: "Next trigger by",
                value: settings.nextTriggerByType,
                options: [NextTriggerBy.customer, NextTriggerBy.merchant],
                display: \.displayName
            )
        ) { [weak self] trigger in
            guard let self else { return }
            self.settings.nextTriggerByType = trigger
            self.setupOptionForNextTrigger()
        }
    }

    func setupOptionForPaymentLayout() {
        bindOption(
            optionForPaymentLayout,
            OptionBinding(
                title: "Payment Layout",
                value: settings.paymentLayout,
                options: Array(PaymentSheet.Layout.allCases),
                display: \.rawValue
            )
        ) { [weak self] layout in
            guard let self else { return }
            self.settings.paymentLayout = layout
            self.setupOptionForPaymentLayout()
        }
    }

    func setupOptionForSubmitType() {
        let defaultOption = "Default (Omitted)"
        bindOption(
            optionForSubmitType,
            OptionBinding(
                title: "Submit Type",
                value: settings.checkoutSubmitType,
                options: [nil] + ExamplesKeys.checkoutSubmitTypeOptions,
                display: { $0?.rawValue ?? defaultOption }
            )
        ) { [weak self] submitType in
            guard let self else { return }
            self.settings.checkoutSubmitType = submitType
            self.setupOptionForSubmitType()
        }
    }

    func setupOptionForLanguage() {
        bindOption(
            optionForLanguage,
            OptionBinding(
                title: "Language",
                value: settings.sdkLang,
                options: ExamplesKeys.sdkLanguageOptions + [nil],
                display: { $0 ?? "Default" }
            )
        ) { [weak self] language in
            guard let self else { return }
            self.settings.sdkLang = language
            self.setupOptionForLanguage()
        }
    }

    func bindSwitch(
        _ view: ConfigSwitchView,
        title: String,
        keyPath: ReferenceWritableKeyPath<ExamplesKeys.AllSettings, Bool>,
        onChange: ((Bool) -> Void)? = nil
    ) {
        view.setup(
            ConfigSwitchViewModel(
                title: title,
                isOn: settings[keyPath: keyPath],
                action: { [weak self] isOn in
                    guard let self else { return }
                    self.settings[keyPath: keyPath] = isOn
                    onChange?(isOn)
                }
            )
        )
    }

    func bindField(
        _ view: ConfigTextField,
        title: String,
        keyPath: ReferenceWritableKeyPath<ExamplesKeys.AllSettings, String>
    ) {
        view.setup(
            ConfigTextFieldViewModel(
                displayName: title,
                text: settings[keyPath: keyPath],
                textDidEndEditing: { [weak self] text in
                    self?.settings[keyPath: keyPath] = text ?? ""
                }
            )
        )
    }

    func bindOptionalField(
        _ view: ConfigTextField,
        title: String,
        keyPath: ReferenceWritableKeyPath<ExamplesKeys.AllSettings, String?>,
        trim: Bool = true
    ) {
        view.setup(
            ConfigTextFieldViewModel(
                displayName: title,
                text: settings[keyPath: keyPath],
                textDidEndEditing: { [weak self] text in
                    guard let self else { return }
                    if trim {
                        self.settings[keyPath: keyPath] = text?
                            .trimmingCharacters(in: .whitespacesAndNewlines)
                            .nilIfEmpty
                    } else {
                        self.settings[keyPath: keyPath] = text
                    }
                }
            )
        )
    }

    func setupSwitches() {
        bindSwitch(
            switchForCheckoutSession,
            title: "Use Checkout Session",
            keyPath: \.useCheckoutSession,
            onChange: { [weak self] _ in
                self?.updateModeDependentUI()
            }
        )
        bindSwitch(switchForForce3DS, title: "Force 3DS", keyPath: \.force3DS)
        bindSwitch(switchForAutoCapture, title: "Auto capture", keyPath: \.autoCapture)
        bindSwitch(switchForExpressCheckout, title: "Express Checkout", keyPath: \.expressCheckout)
    }

    func setupCustomerIDGenerator() {
        fieldForCustomerId.setup(
            ConfigTextFieldViewModel(
                displayName: "Customer ID",
                text: settings.customerId,
                textDidChange: { [weak self] _ in
                    self?.updateCustomerIDGeneratorActionButton()
                    self?.updateCustomerDetailsVisibility()
                },
                textDidEndEditing: { [weak self] text in
                    self?.settings.customerId = text?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
                    self?.updateCustomerDetailsVisibility()
                }
            )
        )
        updateCustomerIDGeneratorActionButton()
        updateCustomerDetailsVisibility()
    }

    func updateCustomerIDGeneratorActionButton() {
        if let id = fieldForCustomerId.textField.text, !id.isEmpty {
            customerIdActionButton.setImage(
                UIImage(systemName: "xmark")?.withTintColor(.awxColor(.iconLink), renderingMode: .alwaysOriginal),
                for: .normal
            )
            customerIdActionButton.setTitle(nil, for: .normal)
        } else {
            customerIdActionButton.setTitle(
                "Generate",
                for: .normal
            )
            customerIdActionButton.setImage(nil, for: .normal)
        }
    }

    func updateCustomerDetailsVisibility() {
        let customerIdText = fieldForCustomerId.textField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let shouldShow = settings.useCheckoutSession &&
            settings.checkoutSessionMode != .setup &&
            customerIdText.isEmpty
        customerDetailsStack.isHidden = !shouldShow
        if shouldShow {
            fieldForCountryCode.isHidden = false
            move(fieldForCountryCode, after: customerDetailsStack)
        } else {
            move(fieldForCountryCode, after: fieldForCurrency)
            fieldForCountryCode.isHidden = settings.useCheckoutSession
        }
    }

    func move(_ view: UIView, after anchorView: UIView) {
        guard let anchorIndex = stack.arrangedSubviews.firstIndex(of: anchorView),
              stack.arrangedSubviews.firstIndex(of: view) != anchorIndex + 1 else {
            return
        }
        stack.removeArrangedSubview(view)
        if let updatedAnchorIndex = stack.arrangedSubviews.firstIndex(of: anchorView) {
            stack.insertArrangedSubview(view, at: updatedAnchorIndex + 1)
        }
    }

    func updateModeDependentUI() {
        let isCheckoutSession = settings.useCheckoutSession
        optionForCheckoutSessionMode.isHidden = !isCheckoutSession
        optionForMethodSaveMode.isHidden = !isCheckoutSession
        optionForSubmitType.isHidden = !isCheckoutSession
        fieldForAccountId.isHidden = !isCheckoutSession
        switchForExpressCheckout.isHidden = isCheckoutSession

        setupOptionForCheckoutSessionMode()
        setupOptionForMethodSaveMode()
        setupOptionForNextTrigger()
        setupCountryCodeField()
        updateCustomerDetailsVisibility()
    }

    func setupCountryCodeField() {
        bindField(
            fieldForCountryCode,
            title: settings.useCheckoutSession ? "Country Code (optional)" : "Country Code",
            keyPath: \.countryCode
        )
    }

    func setupFields() {
        bindOptionalField(fieldForCustomerName, title: "Name (optional)", keyPath: \.customerName)
        bindOptionalField(fieldForCustomerPhone, title: "Phone number (optional)", keyPath: \.customerPhone)
        bindOptionalField(fieldForCustomerEmail, title: "Email (optional)", keyPath: \.customerEmail)
        bindOptionalField(fieldForAPIKey, title: "API key", keyPath: \.apiKey, trim: false)
        bindOptionalField(fieldForClientID, title: "Client ID", keyPath: \.clientId, trim: false)
        bindOptionalField(fieldForAccountId, title: "Account ID", keyPath: \.accountId)
        bindField(fieldForAmount, title: "Amount", keyPath: \.amount)
        bindField(fieldForCurrency, title: "Currency", keyPath: \.currency)
        setupCountryCodeField()
        bindField(fieldForReturnURL, title: "Return URL", keyPath: \.returnUrl)
    }
}

private extension SettingsViewController {
    @objc func onResetButtonTapped() {
        let env = ExamplesKeys.environment
        ExamplesKeys.reset()
        settings = ExamplesKeys.allSettings
        // refresh UI
        reloadData()

        // exit if needed
        guard env == ExamplesKeys.environment else {
            showAlert(message: "Relaunch (manually) required for the new environment to take effect.", buttonTitle: "Exit") {
                exit(0)
            }
            return
        }
        showAlert(message: "Settings cleared") {
            self.navigationController?.popViewController(animated: true)
        }
    }

    @objc func onSaveButtonTapped() {
        // This line of code forces the text field to end editing when the Save button is pressed.
        // It is especially useful for debugging in simulators, where the keyboard is not displayed while editing.
        scrollView.endEditing(true)

        let env = ExamplesKeys.environment
        do {
            try ExamplesKeys.save(settings)
        } catch {
            showAlert(message: error.localizedDescription)
            return
        }
        print(settings)
        // exit if needed
        guard env == ExamplesKeys.environment else {
            showAlert(message: "Relaunch (manually) required for the new environment to take effect.", buttonTitle: "Exit") {
                exit(0)
            }
            return
        }
        showAlert(message: "Settings saved", buttonTitle: "Close") {
            self.navigationController?.popViewController(animated: true)
        }
    }

    @objc func onCustomerIdActionButtonTapped() {
        if let id = fieldForCustomerId.textField.text, !id.isEmpty {
            // clear customerId
            settings.customerId = nil
            setupCustomerIDGenerator()
        } else {
            // generate new customerId
            self.startLoading()
            self.view.endEditing(true)
            let countryCode = settings.countryCode.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
            let address = countryCode.map { CustomerRequest.Address(countryCode: $0) }
            let request = CustomerRequest(
                firstName: "Jason",
                lastName: "Wang",
                email: "john.doe@airwallex.com",
                phoneNumber: "13800000000",
                address: address,
                additionalInfo: ["registered_via_social_media": false,
                                 "registration_date": "2019-09-18",
                                 "first_successful_order_date": "2019-09-18"],
                metadata: ["id": 1],
                apiKey: settings.apiKey,
                clientID: settings.clientId
            )

            let customerFetcher: MerchantAPIClient
//            if settings.useCheckoutSession || settings.environment == .production {
                customerFetcher = DirectAPIClient(
                    apiKey: settings.apiKey,
                    clientID: settings.clientId,
                    environment: settings.environment
                )
//            } else {
//                let baseURL = DemoStoreAPIClient.baseURLForEnvironment(settings.environment)
//                customerFetcher = DemoStoreAPIClient(baseURL: baseURL)
//            }

            Task {
                do {
                    let customer = try await customerFetcher.createCustomer(request: request)
                    self.stopLoading()
                    self.settings.customerId = customer.id
                    self.setupCustomerIDGenerator()
                } catch {
                    self.stopLoading()
                    self.showAlert(message: error.localizedDescription)
                }
            }
        }
    }

    @objc func onVersionLabelTapped() {
        self.scrollView.endEditing(true)
    }
}
