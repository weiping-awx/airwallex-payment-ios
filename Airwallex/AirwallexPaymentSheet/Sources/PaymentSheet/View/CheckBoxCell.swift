//
//  CheckBoxCell.swift
//  Airwallex
//
//  Created by Weiping Li on 2025/1/7.
//  Copyright © 2025 Airwallex. All rights reserved.
//

#if canImport(AirwallexPayment)
import AirwallexPayment
#endif
import UIKit

class CheckBoxCellViewModel {
    private(set) var isSelected: Bool

    let boxInfo: String

    func toggleSelection() {
        isSelected.toggle()
        selectionDidChanged?(isSelected)
    }

    // MARK: -
    private var selectionDidChanged: ((Bool) -> Void)?

    init(
        isSelected: Bool,
        boxInfo: String = "",
        selectionDidChanged: ((Bool) -> Void)? = nil
    ) {
        self.isSelected = isSelected
        self.boxInfo = boxInfo
        self.selectionDidChanged = selectionDidChanged
    }
}

class CheckBoxCell: UICollectionViewCell, ViewConfigurable, ViewReusable {

    private lazy var button: UIButton = {
        let symbolConfig = UIImage.SymbolConfiguration(pointSize: 16)
        let normalImage = UIImage(systemName: "square", withConfiguration: symbolConfig)!
            .withTintColor(.awxColor(.borderPerceivable), renderingMode: .alwaysOriginal)
        let selectedImage = UIImage(systemName: "checkmark.square.fill", withConfiguration: symbolConfig)!
            .withTintColor(.awxColor(.backgroundInteractive), renderingMode: .alwaysOriginal)

        var config = UIButton.Configuration.plain()
        config.contentInsets = .zero
        config.imagePadding = 8
        config.imagePlacement = .leading
        config.titleLineBreakMode = .byWordWrapping
        config.titleAlignment = .leading
        config.baseForegroundColor = .awxColor(.textPrimary)
        config.baseBackgroundColor = .clear
        config.cornerStyle = .fixed
        config.background.backgroundColor = .clear
        config.background.cornerRadius = 0

        let button = UIButton(configuration: config)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.contentHorizontalAlignment = .leading
        button.contentVerticalAlignment = .top
        button.configurationUpdateHandler = { button in
            var updated = button.configuration
            updated?.image = button.isSelected ? selectedImage : normalImage
            updated?.baseBackgroundColor = .clear
            updated?.background.backgroundColor = .clear
            updated?.background.cornerRadius = 0
            button.configuration = updated
        }
        button.addTarget(self, action: #selector(buttonTapped), for: .touchUpInside)
        return button
    }()

    override init(frame: CGRect) {
        super.init(frame: frame)

        contentView.addSubview(button)
        NSLayoutConstraint.activate([
            button.topAnchor.constraint(equalTo: contentView.topAnchor),
            button.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            button.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            button.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            button.heightAnchor.constraint(greaterThanOrEqualToConstant: 24),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private(set) var viewModel: CheckBoxCellViewModel?

    func setup(_ viewModel: CheckBoxCellViewModel) {
        self.viewModel = viewModel
        button.isSelected = viewModel.isSelected
        var config = button.configuration
        var attributes = AttributeContainer()
        attributes.font = .awxFont(.caption2)
        attributes.foregroundColor = .awxColor(.textPrimary)
        config?.attributedTitle = AttributedString(viewModel.boxInfo, attributes: attributes)
        button.configuration = config
        button.setNeedsUpdateConfiguration()
    }

    @objc func buttonTapped() {
        button.isSelected = !button.isSelected
        viewModel?.toggleSelection()
    }
}
