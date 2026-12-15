//
//  PaymentSectionProvider.swift
//  AirwallexPaymentSheet
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import UIKit
#if canImport(AirwallexPayment)
import AirwallexCore
import AirwallexPayment
#endif

enum PaymentSectionType: Hashable {
    case listTitle
    case applePay
    case methodList
    case cardPaymentConsent
    case cardPaymentNew
    case schemaPayment(String)
    case accordion(AccordionSectionController.Position)
}

@MainActor
final class PaymentSectionProvider: CollectionViewSectionProvider {

    let methodProvider: PaymentMethodProvider
    let uiContext: PaymentSheetUIContext
    var configuration: PaymentSheet.Configuration

    private let showsListTitle: Bool
    private let fallsBackToTabLayoutForSingleMethod: Bool
    private let performUpdates: () -> Void
    private(set) var preferConsentPayment = true

    init(
        methodProvider: PaymentMethodProvider,
        uiContext: PaymentSheetUIContext,
        configuration: PaymentSheet.Configuration,
        showsListTitle: Bool,
        fallsBackToTabLayoutForSingleMethod: Bool,
        performUpdates: @escaping () -> Void
    ) {
        self.methodProvider = methodProvider
        self.uiContext = uiContext
        self.configuration = configuration
        self.showsListTitle = showsListTitle
        self.fallsBackToTabLayoutForSingleMethod = fallsBackToTabLayoutForSingleMethod
        self.performUpdates = performUpdates
    }

    var effectiveLayout: PaymentSheet.Layout {
        guard configuration.layout == .accordion else {
            return .tab
        }
        guard fallsBackToTabLayoutForSingleMethod else {
            return .accordion
        }
        return methodProvider.selectableMethods.count <= 1 ? .tab : .accordion
    }

    private var listTitle: String {
        let defaultTitle = NSLocalizedString(
            "Payment Methods",
            bundle: .paymentSheet.language(uiContext.language),
            comment: "title for payment sheet"
        )
        if methodProvider is SinglePaymentMethodProvider {
            // Single-method: use the selected method name instead of the generic list title.
            return methodProvider.selectedMethod?.displayName ?? defaultTitle
        }
        if methodProvider.methods.count == 1,
           let selectedMethod = methodProvider.selectedMethod,
           selectedMethod.name == PaymentMethodKeys.card,
           methodProvider.consents.isEmpty {
            // Use the display name only when Add New Card is the only option available.
            return selectedMethod.displayName
        }
        return defaultTitle
    }

    private var displayMethodTab: Bool {
        if configuration.elementType == .addCard || methodProvider is SinglePaymentMethodProvider {
            return false
        }
        guard effectiveLayout == .tab, !methodProvider.selectableMethods.isEmpty else {
            return false
        }
        if methodProvider.methods.count == 1,
           methodProvider.methods.first?.name == PaymentMethodKeys.card {
            return !methodProvider.consents.isEmpty
        }
        return true
    }

    func sections() -> [PaymentSectionType] {
        var sections = [PaymentSectionType]()
        if showsListTitle {
            sections.append(.listTitle)
        }
        if configuration.elementType == .addCard {
            if methodProvider.method(named: PaymentMethodKeys.card) != nil {
                sections.append(.cardPaymentNew)
            }
            return sections
        }
        switch effectiveLayout {
        case .tab:
            sections.append(contentsOf: sectionsForTabLayout())
        case .accordion:
            sections.append(contentsOf: sectionsForAccordionLayout())
        }
        return sections
    }

    func sectionController(for section: PaymentSectionType) -> AnySectionController<PaymentSectionType, String> {
        // Update uiContext.layout to effective layout before creating section controllers
        uiContext.layout = effectiveLayout

        switch section {
        case .listTitle:
            guard showsListTitle else {
                SDKLogger.error("section not expected: \(section)")
                return fallbackSectionController()
            }
            return listTitleSectionController()
        case .applePay:
            let controller = ApplePaySectionController(
                session: methodProvider.session,
                methodType: methodProvider.applePayMethodType!,
                methodProvider: methodProvider,
                uiContext: uiContext
            )
            return controller.anySectionController()
        case .methodList:
            let controller = PaymentMethodTabSectionController(
                methodProvider: methodProvider,
                uiContext: uiContext
            )
            return controller.anySectionController()
        case .cardPaymentConsent:
            let controller = CardPaymentConsentSectionController(
                methodType: methodProvider.method(named: PaymentMethodKeys.card)!,
                methodProvider: methodProvider,
                uiContext: uiContext,
                addNewCardAction: { [weak self] in
                    guard let self else { return }
                    self.preferConsentPayment = false
                    self.performUpdates()
                }
            )
            return controller.anySectionController()
        case .cardPaymentNew:
            let controller = NewCardPaymentSectionController(
                cardPaymentMethod: methodProvider.method(named: PaymentMethodKeys.card)!,
                methodProvider: methodProvider,
                uiContext: uiContext,
                switchToConsentPaymentAction: { [weak self] in
                    guard let self else { return }
                    self.preferConsentPayment = true
                    self.performUpdates()
                }
            )
            return controller.anySectionController()
        case .schemaPayment(let name):
            let controller = SchemaPaymentSectionController(
                methodType: methodProvider.method(named: name)!,
                methodProvider: methodProvider,
                uiContext: uiContext
            )
            return controller.anySectionController()
        case .accordion(let position):
            let controller = AccordionSectionController(
                position: position,
                methodProvider: methodProvider,
                uiContext: uiContext
            )
            return controller.anySectionController()
        }
    }

    func listBoundaryItemProviders() -> [BoundarySupplementaryItemProvider]? {
        return nil
    }
}

private extension PaymentSectionProvider {

    func sectionsForTabLayout() -> [PaymentSectionType] {
        var sections = [PaymentSectionType]()
        if methodProvider.primaryApplePayMethod != nil {
            sections.append(.applePay)
        }
        if displayMethodTab {
            sections.append(.methodList)
        }
        appendSelectedMethodSection(to: &sections)
        return sections
    }

    func sectionsForAccordionLayout() -> [PaymentSectionType] {
        var sections = [PaymentSectionType]()
        if methodProvider.primaryApplePayMethod != nil {
            sections.append(.applePay)
        }
        if !methodProvider.methodsForAccordionPosition(.top).isEmpty {
            sections.append(.accordion(.top))
        }
        appendSelectedMethodSection(to: &sections)
        if !methodProvider.methodsForAccordionPosition(.bottom).isEmpty {
            sections.append(.accordion(.bottom))
        }
        return sections
    }

    func appendSelectedMethodSection(to sections: inout [PaymentSectionType]) {
        guard let selectedMethodType = methodProvider.selectedMethod else {
            return
        }
        if selectedMethodType.name == PaymentMethodKeys.applePay {
            if methodProvider.primaryApplePayMethod == nil {
                sections.append(.applePay)
            }
        } else if selectedMethodType.name == PaymentMethodKeys.card {
            if preferConsentPayment && !methodProvider.consents.isEmpty {
                sections.append(.cardPaymentConsent)
            } else {
                sections.append(.cardPaymentNew)
            }
        } else if selectedMethodType.hasSchema {
            sections.append(.schemaPayment(selectedMethodType.name))
        }
    }

    func listTitleSectionController() -> AnySectionController<PaymentSectionType, String> {
        let layoutSize = NSCollectionLayoutSize(
            widthDimension: .fractionalWidth(1),
            heightDimension: .estimated(20)
        )
        let item = NSCollectionLayoutItem(layoutSize: layoutSize)
        let group = NSCollectionLayoutGroup.horizontal(layoutSize: layoutSize, subitems: [item])
        let section = NSCollectionLayoutSection(group: group)
        section.contentInsets = .init(top: 32, leading: 16, bottom: 8, trailing: 16)

        let controller = SimpleSectionController(
            section: PaymentSectionType.listTitle,
            item: "list_title",
            layout: section
        ) { [weak self] context, item, indexPath in
            guard let self else { return UICollectionViewCell() }
            let cell = context.dequeueReusableCell(LabelCell.self, for: item, indexPath: indexPath)
            cell.label.text = self.listTitle
            return cell
        }
        return controller.anySectionController()
    }

    func fallbackSectionController() -> AnySectionController<PaymentSectionType, String> {
        let layoutSize = NSCollectionLayoutSize(
            widthDimension: .fractionalWidth(1.0),
            heightDimension: .absolute(1.0)
        )
        let item = NSCollectionLayoutItem(layoutSize: layoutSize)
        let group = NSCollectionLayoutGroup.horizontal(layoutSize: layoutSize, subitems: [item])
        let sectionLayout = NSCollectionLayoutSection(group: group)

        let controller = SimpleSectionController(
            section: PaymentSectionType.listTitle,
            item: UUID().uuidString,
            layout: sectionLayout
        ) { _, _, _ in
            return UICollectionViewCell()
        }
        return controller.anySectionController()
    }
}
