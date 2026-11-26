//
//  PaymentCardinfoCellViewModel.swift
//  Airwallex
//
//  Created by Weiping Li on 2024/12/24.
//  Copyright © 2024 Airwallex. All rights reserved.
//

import UIKit
#if canImport(AirwallexPayment)
import AirwallexCore
import AirwallexPayment
#endif

class CardInfoCollectorCellViewModel: CellViewModelIdentifiable {
    
    var itemIdentifier: String
    let language: AWXPaymentLanguage
    
    var cardNumberConfigurer: CardNumberTextFieldViewModel!
    var expireDataConfigurer: InfoCollectorTextFieldViewModel!
    var cvcConfigurer: InfoCollectorTextFieldViewModel!
    
    var errorHintForCardFields: String? {
        for configurer in [ cardNumberConfigurer, expireDataConfigurer, cvcConfigurer ] {
            if let configurer,
               let errorHint = configurer.errorHint,
               !configurer.isValid {
                return errorHint
            }
        }
        
        return nil
    }
    // MARK: -
    init(itemIdentifier: String,
         cardSchemes: [CardBrand],
         language: AWXPaymentLanguage = .english,
         returnActionHandler: CellReturnActionHandler?,
         reconfigureHandler: @escaping CellReconfigureHandler,
         cardNumberDidEndEditing: @escaping () -> Void) {
        self.itemIdentifier = itemIdentifier
        self.language = language
        cardNumberConfigurer = CardNumberTextFieldViewModel(
            supportedCardSchemes: cardSchemes,
            language: language,
            editingEventObserver: UserEditingEventObserver { event, _ in
                switch event {
                case .editingDidBegin:
                    RiskLogger.log(.inputCardNumber, screen: .createCard)
                case .editingDidEnd:
                    cardNumberDidEndEditing()
                case .editingChanged:
                    reconfigureHandler(itemIdentifier, false)
                default:
                    break
                }
            },
            reconfigureHandler: { reconfigureHandler(itemIdentifier, $1) }
        )
        expireDataConfigurer = InfoCollectorTextFieldViewModel(
            textFieldType: .expires,
            placeholder: "MM / YY",
            clearButtonMode: .whileEditing,
            customInputFormatter: CardExpiryFormatter(),
            customInputValidator: CardExpiryValidator(
                language: language
            ),
            editingEventObserver: BeginEditingEventObserver {
                RiskLogger.log(.inputCardExpiry, screen: .createCard)
            },
            reconfigureHandler: { reconfigureHandler(itemIdentifier, $1) }
        )
        
        cvcConfigurer = InfoCollectorTextFieldViewModel(
            returnActionHandler: { [weak self] textField in
                guard let self, let returnActionHandler else {
                    return false
                }
                return returnActionHandler(self.itemIdentifier, textField)
            },
            cvcValidator: CardCVCValidator(
                maxLengthGetter: { [weak self] in
                    guard let self else { return CardValidator.cvcLength(for: CardBrand(rawValue: "")) }
                    return CardValidator.cvcLength(for: self.cardNumberConfigurer.currentBrand)
                },
                language: language
            ),
            language: language,
            editingEventObserver: BeginEditingEventObserver {
                RiskLogger.log(.inputCardCVC, screen: .createCard)
            },
            reconfigureHandler: { reconfigureHandler(itemIdentifier, $1) }
        )
    }
}

extension CardInfoCollectorCellViewModel {
    func cardFromCollectedInfo(name: String? = nil, billing: ContactInfo? = nil) -> Card {
        Card(
            number: cardNumberConfigurer.text,
            expiryMonth: expireDataConfigurer.text.map { String($0.prefix(2)) },
            expiryYear: expireDataConfigurer.text.map { String($0.suffix(2)) },
            cvc: cvcConfigurer.text,
            name: name,
            billing: billing
        )
    }
    
    func updateValidStatusForCheckout() {
        let arr: [InfoCollectorTextFieldViewModel] = [cardNumberConfigurer, expireDataConfigurer, cvcConfigurer]
        for configurer in arr {
            //  force configurer to check valid status if user left this field untouched
            configurer.handleDidEndEditing(reconfigureStrategy: .onValidationChange)
        }
    }
}

extension CardInfoCollectorCellViewModel: ViewModelValidatable {
    func validate() throws(AirwallexError) {
        for configurer in [cardNumberConfigurer, expireDataConfigurer, cvcConfigurer] {
            try configurer?.validate()
        }
    }
}
