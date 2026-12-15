//
//  CheckoutButtonCell.swift
//  Airwallex
//
//  Created by Weiping Li on 2024/12/26.
//  Copyright © 2024 Airwallex. All rights reserved.
//

import UIKit
#if canImport(AirwallexPayment)
import AirwallexCore
import AirwallexPayment
#endif

struct CheckoutButtonCellViewModel {
    /// Merchant-supplied title. Wins over `submitType`.
    let customTitle: String?
    /// Checkout-session-derived intent.
    let submitType: SubmitType?
    /// Fallback when both above are nil: "Pay" for a one-off amount, "Confirm" for recurring.
    let showsPayAsCta: Bool
    let language: PaymentLanguage
    let checkoutAction: () -> Void

    var title: String {
        if let customTitle {
            return customTitle
        }
        if let submitType {
            return submitType.localizedTitle(language)
        }
        return showsPayAsCta
            ? NSLocalizedString("Pay", bundle: .paymentSheet.language(language), comment: "checkout button title for one-off payment")
            : NSLocalizedString("Confirm", bundle: .paymentSheet.language(language), comment: "checkout button title for recurring payment")
    }

    init(
        customTitle: String? = nil,
        submitType: SubmitType? = nil,
        showsPayAsCta: Bool = true,
        language: PaymentLanguage = .english,
        checkoutAction: @escaping () -> Void
    ) {
        self.customTitle = customTitle
        self.submitType = submitType
        self.showsPayAsCta = showsPayAsCta
        self.language = language
        self.checkoutAction = checkoutAction
    }
}

extension SubmitType {
    /// Localized checkout button title for this intent.
    func localizedTitle(_ language: PaymentLanguage) -> String {
        switch rawValue {
        case SubmitType.pay.rawValue:
            return NSLocalizedString("Pay", bundle: .paymentSheet.language(language), comment: "checkout button title for pay intent")
        case SubmitType.book.rawValue:
            return NSLocalizedString("Book", bundle: .paymentSheet.language(language), comment: "checkout button title for book intent")
        case SubmitType.subscribe.rawValue:
            return NSLocalizedString("Subscribe", bundle: .paymentSheet.language(language), comment: "checkout button title for subscribe intent")
        case SubmitType.save.rawValue:
            return NSLocalizedString("Save", bundle: .paymentSheet.language(language), comment: "checkout button title for save intent")
        default:
            return NSLocalizedString("Pay", bundle: .paymentSheet.language(language), comment: "checkout button title for pay intent")
        }
    }
}

class CheckoutButtonCell: UICollectionViewCell, ViewReusable, ViewConfigurable {
    
    private lazy var button: UIButton = {
        let view = UIButton(type: .custom)
        view.translatesAutoresizingMaskIntoConstraints = false
        view.setTitle("Pay", for: .normal)
        view.addTarget(self, action: #selector(onButtonTapped), for: .touchUpInside)
        view.addTarget(self, action: #selector(onButtonTouchDown), for: .touchDown)
        view.addTarget(self, action: #selector(onButtonTouchUp), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        
        view.setTitleColor(.awxColor(.textInverse), for: .normal)
        view.titleLabel?.font = .awxFont(.headline1, weight: .bold)
        view.backgroundColor = UIColor.awxColor(.backgroundInteractive)
        view.layer.cornerRadius = 8
        view.layer.masksToBounds = true
        return view
    }()
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.addSubview(button)
        
        let constraints = [
            button.topAnchor.constraint(equalTo: contentView.topAnchor),
            button.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            button.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            button.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            button.heightAnchor.constraint(equalToConstant: 52).priority(.required - 1),
        ]
        NSLayoutConstraint.activate(constraints)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private(set) var viewModel: CheckoutButtonCellViewModel?
    
    func setup(_ viewModel: CheckoutButtonCellViewModel) {
        self.viewModel = viewModel
        button.setTitle(viewModel.title, for: .normal)
    }
    
    @objc func onButtonTapped() {
        viewModel?.checkoutAction()
    }

    @objc private func onButtonTouchDown() {
        UIView.animate(withDuration: 0.1) {
            self.button.alpha = 0.9
        }
    }

    @objc private func onButtonTouchUp() {
        UIView.animate(withDuration: 0.3) {
            self.button.alpha = 1.0
        }
    }
}
