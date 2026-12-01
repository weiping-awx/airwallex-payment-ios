//
//  ConsentNoticeCell.swift
//  Airwallex
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexPayment)
import AirwallexPayment
#endif
import UIKit

class ConsentNoticeCell: UICollectionViewCell, ViewReusable, ViewConfigurable {

    private let label: UILabel = {
        let view = UILabel()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.font = .awxFont(.caption2)
        view.textColor = .awxColor(.textSecondary)
        view.numberOfLines = 0
        view.lineBreakMode = .byWordWrapping
        return view
    }()

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.addSubview(label)
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: contentView.topAnchor),
            label.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            label.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            label.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private(set) var viewModel: String?

    func setup(_ viewModel: String) {
        self.viewModel = viewModel
        label.text = viewModel
    }
}
