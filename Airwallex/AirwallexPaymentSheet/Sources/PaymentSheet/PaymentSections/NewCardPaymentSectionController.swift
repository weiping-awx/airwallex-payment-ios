//
//  NewCardPaymentSectionController.swift
//  Airwallex
//
//  Created by Weiping Li on 2024/12/23.
//  Copyright © 2024 Airwallex. All rights reserved.
//

import AirwallexRisk
import UIKit
#if canImport(AirwallexPayment)
import AirwallexPayment
#endif
    
// MARK: - Item Identifiers
private extension String {
    static let accordionKey = "accordionKey"
    static let consentToggle = "consentToggle"
    static let cardInfo = "cardInfo"
    static let checkoutButton = "checkoutButton"
    static let mitConsentNotice = "mitConsentNotice"
    /// display this item only when session is one-off && has customerId
    static let saveCardToggle = "saveCardToggle"
    static let unionPayWarning = "unionPayWarning"
    // billing fields
    static let cardholderName = "cardholderName"
    static let billingFieldEmail = "billingFieldEmail"
    static let billingFieldPhone = "billingFieldPhone"
    static let billingFieldAddress = "billingFieldAddress"
    static let billingFieldCountryCode = "billingFieldCountryCode"
}
    
class NewCardPaymentSectionController: NSObject, PaymentSectionController {
    typealias SectionItem = CompoundItem<PaymentSectionType, String>
    static let subType = "card"
    
    private var methodType: PaymentMethodTypeConfig

    let methodProvider: PaymentMethodProvider
    let uiContext: PaymentSheetUIContext
    private var language: PaymentLanguage {
        uiContext.language
    }
    private let switchToConsentPaymentAction: () -> Void
    private var shouldSaveCard = false
    private var shouldReuseShippingAddress: Bool
    /// Shared address-rule provider for this section. Kept as a stored property so the JSON
    /// is parsed at most once per section, and so the billing view model uses the same instance.
    private let addressRuleProvider = AddressRuleProvider()
    
    private lazy var viewModelForAccordionKey = PaymentMethodCellViewModel(
        name: methodType.name,
        displayName: methodType.displayName,
        imageURL: methodType.resources.logoURL,
        isSelected: true,
        imageLoader: uiContext.imageLoader,
        cardBrands: []
    )
    
    private lazy var viewModelForConsentToggle = CardPaymentToggleCellViewModel(
        title: NSLocalizedString("Add new", bundle: .paymentSheet.language(language), comment: "add card section - section title"),
        actionTitle: NSLocalizedString("Keep using saved cards", bundle: .paymentSheet.language(language), comment: "add card section - button to switch to consent list"),
        buttonAction: { [weak self] in
            guard let self else { return }
            self.switchToConsentPaymentAction()
            
            analytics.log(
                action: .selectPayment,
                extraInfo: [
                    .paymentMethod: PaymentMethodKeys.card,
                    .subtype: CardPaymentConsentSectionController.subType
                ]
            )
        }
    )
    private var viewModelForCardInfo: CardInfoCollectorCellViewModel!
    private(set) var viewModelForCardholderName: InfoCollectorCellViewModel<String>?
    private(set) var viewModelForEmail: InfoCollectorCellViewModel<String>?
    private(set) var viewModelForPhoneNumber: InfoCollectorCellViewModel<String>?
    private(set) var viewModelForCountryCode: CountrySelectionCellViewModel?
    private(set) var viewModelForBillingAddress: BillingInfoCellViewModel?

    init(cardPaymentMethod: PaymentMethodTypeConfig,
         methodProvider: PaymentMethodProvider,
         uiContext: PaymentSheetUIContext,
         switchToConsentPaymentAction: @escaping () -> Void) {
        assert(cardPaymentMethod.name == PaymentMethodKeys.card, "invalid method")
        self.methodType = cardPaymentMethod
        self.methodProvider = methodProvider
        self.uiContext = uiContext
        self.switchToConsentPaymentAction = switchToConsentPaymentAction
        self.shouldReuseShippingAddress = false
        super.init()
        // `addressRuleProvider` is a stored property, so it's only accessible after `super.init()`.
        self.shouldReuseShippingAddress = methodProvider.session.billing?.address.map {
            addressRuleProvider.isValid($0)
        } ?? false
        createViewModelForRequiredFields()
        self.shouldSaveCard = resolvedShouldSaveCard()
    }
    
    // MARK: - SectionController
    private(set) var context: CollectionViewContext<PaymentSectionType, String>!
    
    let section = PaymentSectionType.cardPaymentNew
    
    var items: [String] {
        var items = [String]()
        if uiContext.layout == .accordion {
            items.append(.accordionKey)
        }
    
        if !methodProvider.consents.isEmpty {
            items.append(.consentToggle)
        }
    
        let viewModels: [(any CellViewModelIdentifiable)?] = [
            viewModelForCardInfo,
            viewModelForCardholderName,
            viewModelForEmail,
            viewModelForPhoneNumber,
            viewModelForBillingAddress,
            viewModelForCountryCode
        ]
        for viewModel in viewModels {
            if let identifier = viewModel?.itemIdentifier as? String {
                items.append(identifier)
            }
        }
    
        if shouldShowSaveCardToggle {
            items.append(.saveCardToggle)
        }
        if shouldSaveCard && viewModelForCardInfo.cardNumberConfigurer.currentBrand == .unionPay {
            items.append(.unionPayWarning)
        }
    
        items.append(.checkoutButton)
        if shouldShowMitConsentNotice {
            items.append(.mitConsentNotice)
        }
        return items
    }
    
    func bind(context: CollectionViewContext<PaymentSectionType, String>) {
        self.context = context
    }
    
    func cell(for sectionItem: SectionItem, at indexPath: IndexPath) -> UICollectionViewCell {
        let item = sectionItem.item
    
        switch item {
        case .accordionKey:
            let cell = context.dequeueReusableCell(AccordionSelectedMethodCell.self, for: sectionItem, indexPath: indexPath)
            cell.setup(viewModelForAccordionKey)
            return cell
        case .consentToggle:
            let cell = context.dequeueReusableCell(CardPaymentToggleCell.self, for: sectionItem, indexPath: indexPath)
            cell.setup(viewModelForConsentToggle)
            return cell
        case .cardInfo:
            let cell = context.dequeueReusableCell(CardInfoCollectorCell.self, for: sectionItem, indexPath: indexPath)
            cell.setup(viewModelForCardInfo)
            return cell
        case .checkoutButton:
            let cell = context.dequeueReusableCell(CheckoutButtonCell.self, for: sectionItem, indexPath: indexPath)
            cell.setup(makeCheckoutButtonViewModel(checkoutAction: checkout))
            return cell
        case .mitConsentNotice:
            let cell = context.dequeueReusableCell(ConsentNoticeCell.self, for: sectionItem, indexPath: indexPath)
            cell.setup(mitConsentNoticeText)
            return cell
        case .saveCardToggle:
            let cell = context.dequeueReusableCell(CheckBoxCell.self, for: sectionItem, indexPath: indexPath)
            let viewModel = CheckBoxCellViewModel(
                isSelected: shouldSaveCard,
                boxInfo: saveCardCheckboxInfo,
                selectionDidChanged: toggleCardSaving
            )
            cell.setup(viewModel)
            return cell
        case .billingFieldAddress:
            let cell = context.dequeueReusableCell(BillingInfoCell.self, for: sectionItem, indexPath: indexPath)
            if let viewModelForBillingAddress {
                cell.setup(viewModelForBillingAddress)
            } else {
                assert(false)
            }
            return cell
        case .unionPayWarning:
            let cell = context.dequeueReusableCell(WarningViewCell.self, for: sectionItem, indexPath: indexPath)
            let message = NSLocalizedString("For UnionPay, only credit cards can be saved. Click “Pay” to proceed with a one time payment or use another card if you would like to save it for future use.", bundle: .paymentSheet.language(language), comment: "add card section - UnionPay warning message")
            cell.setup(message)
            return cell
        case .cardholderName:
            let cell = context.dequeueReusableCell(InfoCollectorCell.self, for: sectionItem, indexPath: indexPath)
            if let viewModelForCardholderName {
                cell.setup(viewModelForCardholderName)
            } else {
                assert(false)
            }
            return cell
        case .billingFieldEmail:
            let cell = context.dequeueReusableCell(InfoCollectorCell.self, for: sectionItem, indexPath: indexPath)
            if let viewModelForEmail {
                cell.setup(viewModelForEmail)
            } else {
                assert(false)
            }
            return cell
        case .billingFieldPhone:
            let cell = context.dequeueReusableCell(InfoCollectorCell.self, for: sectionItem, indexPath: indexPath)
            if let viewModelForPhoneNumber {
                cell.setup(viewModelForPhoneNumber)
            } else {
                assert(false)
            }
            return cell
        case .billingFieldCountryCode:
            let cell = context.dequeueReusableCell(CountrySelectionCell.self, for: sectionItem, indexPath: indexPath)
            if let viewModelForCountryCode {
                cell.setup(viewModelForCountryCode)
            } else {
                assert(false)
            }
            return cell
        default:
            assert(false, "unexpected item: \(item)")
            return UICollectionViewCell()
        }
    }
    
    func collectionView(didSelectItem sectionItem: SectionItem, at indexPath: IndexPath) {
        context.endEditing()
    }
    
    func layout(environment: any NSCollectionLayoutEnvironment) -> NSCollectionLayoutSection {
        let layoutSize = NSCollectionLayoutSize(
            widthDimension: .fractionalWidth(1),
            heightDimension: .estimated(44)
        )
        let item = NSCollectionLayoutItem(layoutSize: layoutSize)
        let group = NSCollectionLayoutGroup.horizontal(layoutSize: layoutSize, subitems: [item])
        let section = NSCollectionLayoutSection(group: group)
        section.interGroupSpacing = 16
        switch uiContext.layout {
        case .tab:
            section.contentInsets = .init(horizontal: uiContext.isEmbedded ? 0 : 16)
        case .accordion:
            let sectionHorizontal: CGFloat = uiContext.isEmbedded ? 24 : 40
            section.contentInsets = NSDirectionalEdgeInsets(top: 16, leading: sectionHorizontal, bottom: 24, trailing: sectionHorizontal)

            // Layout for decoration - rounded corner
            let elementKind = AccordionSectionController.backgroundElementKind
            context.register(
                RoundedCornerDecorationView.self,
                forDecorationViewOfKind: elementKind
            )
            let sectionBackgroundDecoration = NSCollectionLayoutDecorationItem.background(elementKind: elementKind)
            sectionBackgroundDecoration.contentInsets = NSDirectionalEdgeInsets(
                horizontal: uiContext.isEmbedded ? 0 : 16
            )
            section.decorationItems = [sectionBackgroundDecoration]
        }
        return section
    }
    
    func sectionWillDisplay() {
        RiskLogger.log(.showCreateCard, screen: .createCard)
        
        analytics.log(
            paymentMethodView: .card,
            extraInfo: [
                .subtype: Self.subType,
                .supportedSchemes: supportedCardSchemes.map(\.rawValue)
            ]
        )
    }
}
    
private extension NewCardPaymentSectionController {
    
    var shouldShowSaveCardToggle: Bool {
        if case .collectConsent = session.cardSavePolicy {
            return true
        }
        return false
    }

    var shouldShowMitConsentNotice: Bool {
        session.cardSavePolicy == .automatic(nextTriggeredBy: .merchant)
    }

    var saveCardCheckboxInfo: String {
        if session.cardSavePolicy == .collectConsent(nextTriggeredBy: .merchant) {
            let format = NSLocalizedString(
                "By checking this box, you authorise %1$@ to charge this card for this and future payments in accordance with their terms.",
                bundle: .paymentSheet.language(language),
                comment: "add card section - MIT consent checkbox copy"
            )
            return String(format: format, session.businessName)
        }
        return NSLocalizedString(
            "Save my card for future payments",
            bundle: .paymentSheet.language(language),
            comment: "add card section - toggle for card saving"
        )
    }

    var mitConsentNoticeText: String {
        let format = NSLocalizedString(
            "By confirming, you authorise %1$@ to charge this card for this and future payments in accordance with their terms.",
            bundle: .paymentSheet.language(language),
            comment: "add card section - MIT consent notice under confirm button"
        )
        return String(format: format, session.businessName)
    }

    var supportedCardSchemes: [CardBrand] {
        methodProvider.supportedCardSchemes.includingMaestroIfNeeded
    }

    func resolvedShouldSaveCard() -> Bool {
        shouldShowSaveCardToggle && uiContext.autoSaveCardForFuturePayments
    }
    
    func checkout() {
        context.endEditing()
        analytics.log(
            action: .tapPayButton,
            extraInfo: [
                .paymentMethod: PaymentMethodKeys.card,
                .subtype: Self.subType
            ]
        )

        // Validation phase
        do {
            try validateForCheckout()
        } catch {
            handleValidationFailure(error)
            return
        }

        // Confirm payment phase
        RiskLogger.log(.clickPaymentButton, screen: .createCard)
        SDKLogger.info("Start payment. Intent ID: \(session.paymentIntentId ?? "")")

        let billingInfo = createBillingInfo()
        let card = viewModelForCardInfo.cardFromCollectedInfo(
            name: viewModelForCardholderName?.text?.trimmed,
            billing: billingInfo.populated
        )
        confirmCardPayment(card: card)
    }

    func validateForCheckout() throws {
        // validate card info
        let forCardValidation: [ViewModelValidatable?] = [
            viewModelForCardInfo,
            viewModelForCardholderName
        ]
        for viewModel in forCardValidation {
            try viewModel?.validate()
        }

        // validate billing info
        let forBillingValidation: [ViewModelValidatable?] = [
            viewModelForEmail,
            viewModelForPhoneNumber,
            viewModelForBillingAddress,
            viewModelForCountryCode
        ]
        for viewModel in forBillingValidation {
            try viewModel?.validate()
        }
    }

    func handleValidationFailure(_ error: Error) {
        viewModelForCardInfo.updateValidStatusForCheckout()
        viewModelForBillingAddress?.updateValidStatusForCheckout()
        let otherViewModels: [InfoCollectorTextFieldViewModel?] = [
            viewModelForCardholderName,
            viewModelForEmail,
            viewModelForPhoneNumber,
            viewModelForCountryCode
        ]
        for viewModel in otherViewModels {
            viewModel?.handleDidEndEditing(reconfigureStrategy: .onValidationChange)
        }

        scrollToFirstInvalidField()

        let message = error.localizedDescription

        analytics.log(
            action: .cardPaymentValidation,
            extraInfo: [
                .message: message,
                .subtype: Self.subType
            ]
        )
        SDKLogger.error("Payment failed. Intent ID: \(session.paymentIntentId ?? ""). Reason: \(message)")
    }

    func scrollToFirstInvalidField() {
        // Check view models in the same order as validateForCheckout
        let validatableItems: [(viewModel: (any ViewModelValidatable)?, itemIdentifier: String)] = [
            (viewModelForCardInfo, .cardInfo),
            (viewModelForCardholderName, .cardholderName),
            (viewModelForEmail, .billingFieldEmail),
            (viewModelForPhoneNumber, .billingFieldPhone),
            (viewModelForBillingAddress, .billingFieldAddress),
            (viewModelForCountryCode, .billingFieldCountryCode)
        ]
        for entry in validatableItems {
            guard let viewModel = entry.viewModel else { continue }
            do {
                try viewModel.validate()
            } catch {
                let item = sectionItem(entry.itemIdentifier)
                if uiContext.isEmbedded {
                    if let view = context.cellForItem(item) {
                        uiContext.paymentElement?.notifyValidationFailed(
                            for: methodType.name,
                            invalidInputView: view
                        )
                    }
                } else {
                    context.ensureVisible(for: item)
                }
            }
        }
    }

    func confirmCardPayment(card: Card) {
        let saveCard: Bool? = shouldShowSaveCardToggle ? shouldSaveCard : nil
        confirmPayment(method: PaymentMethodKeys.card) {
            await self.paymentContext.confirmCardPayment(
                with: card,
                saveCard: saveCard
            )
        }
    }

    func createBillingInfo() -> ContactInfo {
        let cardholder = viewModelForCardholderName.map { ContactInfo(name: $0.text?.trimmed) }
        let address: Address?
        if let collected = viewModelForBillingAddress?.billingAddressFromCollectedInfo() {
            address = collected
        } else if let countryCode = viewModelForCountryCode?.country?.countryCode {
            address = Address(countryCode: countryCode)
        } else {
            address = nil
        }
        let collected = ContactInfo(
            firstName: cardholder?.firstName,
            lastName: cardholder?.lastName,
            email: viewModelForEmail?.text?.trimmed,
            phoneNumber: viewModelForPhoneNumber?.text?.trimmed,
            address: address
        )
        if session.isCheckoutSession {
            return ContactInfo(merging: collected, with: session.billing)
        }
        return collected
    }
    
    func triggerCountrySelection() {
        context.endEditing()
        let controller = CountryListViewController()
        controller.language = language
        controller.delegate = self
        controller.selectedCountry = viewModelForBillingAddress?.selectedCountry ?? viewModelForCountryCode?.country
        let nav = UINavigationController(rootViewController: controller)
        UIViewController.topMost?.present(nav, animated: true)
    }

    func triggerSubdivisionSelection() {
        guard let viewModel = viewModelForBillingAddress,
              let stateSpec = viewModel.currentFields.first(where: { $0.kind == .state }),
              let options = stateSpec.subdivision else {
            assert(false)
            return
        }
        context.endEditing()
        let controller = SubdivisionListViewController()
        controller.language = language
        controller.delegate = self
        controller.items = options
        controller.selectedOption = viewModel.stateDropdownConfigurer?.selection
        let nav = UINavigationController(rootViewController: controller)
        UIViewController.topMost?.present(nav, animated: true)
    }
    
    func toggleReuseShippingAddress() {
        shouldReuseShippingAddress.toggle()
        analytics.log(
            action: .toggleBillingAddress,
            extraInfo: [
                .value: shouldReuseShippingAddress,
                .subtype: Self.subType
            ]
        )
        let viewModel = createBillingAddressViewModel(reuseShippingAddress: shouldReuseShippingAddress)
        viewModelForBillingAddress = viewModel
        context.reconfigure(items: [sectionItem(viewModel.itemIdentifier)], invalidateLayout: true) { cell in
            guard let cell = cell as? BillingInfoCell else { return }
            cell.setup(viewModel)
        }
    }
    
    func toggleCardSaving(_ shouldSaveCard: Bool) {
        analytics.log(
            action: .saveCard,
            extraInfo: [
                .value: shouldSaveCard,
                .subtype: Self.subType
            ]
        )
        self.shouldSaveCard = shouldSaveCard
        if viewModelForCardInfo.cardNumberConfigurer.currentBrand == .unionPay {
            // show warning view for union pay card
            context.performUpdates(section)
        }
    }
    
    func createBillingAddressViewModel(reuseShippingAddress: Bool) -> BillingInfoCellViewModel {
        BillingInfoCellViewModel(
            itemIdentifier: .billingFieldAddress,
            prefilledAddress: session.billing?.address,
            defaultCountryCode: session.countryCode,
            reusePrefilledAddress: reuseShippingAddress,
            ruleProvider: addressRuleProvider,
            language: language,
            countrySelectionHandler: { [weak self] in
                self?.triggerCountrySelection()
            },
            subdivisionSelectionHandler: { [weak self] in
                self?.triggerSubdivisionSelection()
            },
            toggleReuseSelection: { [weak self] in
                guard let self else { return }
                self.toggleReuseShippingAddress()
            },
            cellReconfigureHandler: { [weak self] itemIdentifier, invalidateLayout in
                guard let self else { return }
                self.context.reconfigure(items: [sectionItem(itemIdentifier)], invalidateLayout: invalidateLayout)
            }
        )
    }
    
    func createViewModelForRequiredFields() {
        viewModelForCardInfo = CardInfoCollectorCellViewModel(
            itemIdentifier: .cardInfo,
            cardSchemes: supportedCardSchemes,
            language: language,
            returnActionHandler: { [weak self] identifier, _ in
                guard let self else { return false }
                return self.context.activateNextRespondableCell(
                    section: self.section,
                    sectionItem: self.sectionItem(identifier)
                )
            },
            reconfigureHandler: { [weak self] itemIdentifier, invalidateLayout in
                guard let self else { return }
                self.context.reconfigure(items: [sectionItem(itemIdentifier)], invalidateLayout: invalidateLayout)
            },
            cardNumberDidEndEditing: { [weak self] in
                guard let self else { return }
                // perform updates to hide or show unionpay warning view if necessary
                self.context.performUpdates(self.section)
            }
        )
    
        let returnActionHandler: (String, UIResponder) -> Bool = { [weak self] itemIdentifier, _ in
            guard let self else { return false }
            return self.context.activateNextRespondableCell(
                section: self.section,
                sectionItem: self.sectionItem(itemIdentifier)
            )
        }
    
        if uiContext.requiredBillingContactFields.contains(.name) {
            let firstName = session.billing?.firstName ?? ""
            let lastName = session.billing?.lastName ?? ""
            let text = (firstName + " " + lastName).trimmed
            viewModelForCardholderName = InfoCollectorCellViewModel(
                itemIdentifier: .cardholderName,
                textFieldType: .nameOnCard,
                title: NSLocalizedString("Name on card", bundle: .paymentSheet.language(language), comment: "add card section - billing field"),
                language: language,
                text: text,
                returnKeyType: .next,
                returnActionHandler: returnActionHandler,
                editingEventObserver: BeginEditingEventObserver {
                    RiskLogger.log(.inputCardHolderName, screen: .createCard)
                },
                cellReconfigureHandler: { [weak self] itemIdentifier, invalidateLayout in
                    guard let self else { return }
                    self.context.reconfigure(items: [sectionItem(itemIdentifier)], invalidateLayout: invalidateLayout)
                }
            )
        }
        if uiContext.requiredBillingContactFields.contains(.email) {
            viewModelForEmail = InfoCollectorCellViewModel(
                itemIdentifier: .billingFieldEmail,
                textFieldType: .email,
                title: NSLocalizedString("Email", bundle: .paymentSheet.language(language), comment: "add card section - billing field"),
                language: language,
                text: session.billing?.email,
                returnKeyType: .next,
                returnActionHandler: returnActionHandler,
                cellReconfigureHandler: { [weak self] itemIdentifier, invalidateLayout in
                    guard let self else { return }
                    self.context.reconfigure(items: [sectionItem(itemIdentifier)], invalidateLayout: invalidateLayout)
                }
            )
        }
        if uiContext.requiredBillingContactFields.contains(.phone) {
            viewModelForPhoneNumber = InfoCollectorCellViewModel(
                itemIdentifier: .billingFieldPhone,
                textFieldType: .phoneNumber,
                title: NSLocalizedString("Phone number", bundle: .paymentSheet.language(language), comment: "add card section - billing field"),
                language: language,
                text: session.billing?.phoneNumber,
                returnKeyType: .next,
                returnActionHandler: returnActionHandler,
                cellReconfigureHandler: { [weak self] itemIdentifier, invalidateLayout in
                    guard let self else { return }
                    self.context.reconfigure(items: [sectionItem(itemIdentifier)], invalidateLayout: invalidateLayout)
                }
            )
        }
    
        if uiContext.requiredBillingContactFields.contains(.address) {
            viewModelForBillingAddress = createBillingAddressViewModel(reuseShippingAddress: shouldReuseShippingAddress)
        } else if uiContext.requiredBillingContactFields.contains(.countryCode) {
            var country: AWXCountry?
            if let countryCode = session.billing?.address?.countryCode {
                country = AWXCountry(code: countryCode, language: language)
            } else {
                country = AWXCountry(code: session.countryCode, language: language)
            }
            viewModelForCountryCode = CountrySelectionCellViewModel(
                country: country,
                itemIdentifier: .billingFieldCountryCode,
                title: NSLocalizedString("Billing country or region", bundle: .paymentSheet.language(language), comment: "add card section - billing info"),
                language: language,
                handleUserInteraction: { [weak self] in
                    self?.triggerCountrySelection()
                },
                cellReconfigureHandler: { [weak self] itemIdentifier, invalidateLayout in
                    guard let self else { return }
                    self.context.reconfigure(items: [sectionItem(itemIdentifier)], invalidateLayout: invalidateLayout)
                }
            )
        }
    }
}
    
extension NewCardPaymentSectionController: CountryListViewControllerDelegate {
    func countryListViewController(_ controller: CountryListViewController, didSelect country: AWXCountry) {
        controller.dismiss(animated: true)
        assert(viewModelForBillingAddress != nil || viewModelForCountryCode != nil, "one of the viewmodel should exist")
        if let viewModelForBillingAddress {
            viewModelForBillingAddress.selectedCountry = country
        } else if let viewModelForCountryCode {
            viewModelForCountryCode.country = country
        }
    }
}

extension NewCardPaymentSectionController: SubdivisionListViewControllerDelegate {
    func subdivisionListViewController(_ controller: SubdivisionListViewController, didSelect option: SubdivisionOption) {
        controller.dismiss(animated: true)
        viewModelForBillingAddress?.stateDropdownConfigurer?.selection = option
    }
}

extension Array where Element == CardBrand {
    /// Appends `.maestro` when `.mastercard` is supported and `.maestro` is absent.
    var includingMaestroIfNeeded: [CardBrand] {
        guard contains(.mastercard) && !contains(.maestro) else { return self }
        return self + [.maestro]
    }
}
    
