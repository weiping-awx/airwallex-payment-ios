//
//  GetPaymentMethodsViewController.swift
//  Examples
//
//  Created by Weiping Li on 2025/1/23.
//  Copyright © 2025 Airwallex. All rights reserved.
//

import Airwallex
import UIKit

class GetPaymentMethodsViewController: UITableViewController {
    private let sectionIdentifier = "section"
    private lazy var dataSource: UITableViewDiffableDataSource = UITableViewDiffableDataSource<String, String>(tableView: tableView) { [weak self] tableView, indexPath, _ in
        guard let self else { return UITableViewCell() }
        let methodType = self.items[indexPath.row]
        guard let cell = tableView.dequeueReusableCell(withIdentifier: reuseIdentifier) else {
            let cell = UITableViewCell(style: .subtitle, reuseIdentifier: reuseIdentifier)
            configCell(cell, methodType: methodType)
            return cell
        }
        configCell(cell, methodType: methodType)
        return cell
    }

    private func configCell(_ cell: UITableViewCell, methodType: PaymentMethodTypeConfig) {
        let cellID = ObjectIdentifier(cell)
        imageTasks[cellID]?.cancel()
        imageTasks[cellID] = nil

        cell.textLabel?.textColor = .awxColor(.textPrimary)
        cell.textLabel?.text = methodType.displayName
        cell.detailTextLabel?.text = methodType.transactionMode.rawValue
        cell.imageView?.image = nil

        guard let logoURL = methodType.resources.logoURL,
              let imageView = cell.imageView else {
            cell.setNeedsLayout()
            return
        }

        imageTasks[cellID] = Task { [weak self, weak cell, weak imageView] in
            let image: UIImage?
            if let (data, _) = try? await URLSession.shared.data(from: logoURL) {
                image = UIImage(data: data)
            } else {
                image = nil
            }
            guard !Task.isCancelled else { return }
            self?.imageTasks[cellID] = nil
            imageView?.image = image
            cell?.setNeedsLayout()
        }
    }
    
    private lazy var storeAPIClient = Airwallex.apiClient
    private var paymentContext: PaymentContext?
    private lazy var items = [PaymentMethodTypeConfig]()
    private var imageTasks = [ObjectIdentifier: Task<Void, Never>]()
    
    private let reuseIdentifier = "reuseIdentifier"
    
    private lazy var topView: TopView = {
        let view = TopView()
        view.translatesAutoresizingMaskIntoConstraints = false
        let viewModel = TopViewModel(title: "Get payment methods")
        view.setup(viewModel)
        return view
    }()
    
    private let activityIndicator: UIActivityIndicatorView = {
        let view = UIActivityIndicatorView(style: .large)
        view.translatesAutoresizingMaskIntoConstraints = false
        view.hidesWhenStopped = true
        return view
    }()
    
    override func viewDidLoad() {
        super.viewDidLoad()
        customizeNavigationBackButton()
        
        view.backgroundColor = .awxColor(.backgroundPrimary)
        let refreshControl = UIRefreshControl()
        refreshControl.addTarget(self, action: #selector(onRefreshControlTriggered), for: .valueChanged)
        tableView.refreshControl = refreshControl
        
        tableView.addSubview(activityIndicator)
        
        let tableHeaderView = UIView()
        tableHeaderView.translatesAutoresizingMaskIntoConstraints = false
        tableHeaderView.addSubview(topView)
        tableView.tableHeaderView = tableHeaderView
        
        let constraints = [
            activityIndicator.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            activityIndicator.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            
            tableHeaderView.widthAnchor.constraint(equalTo: tableView.widthAnchor),
            tableHeaderView.heightAnchor.constraint(equalToConstant: 64),
            topView.topAnchor.constraint(equalTo: tableHeaderView.topAnchor, constant: 8),
            topView.leadingAnchor.constraint(equalTo: tableHeaderView.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            topView.trailingAnchor.constraint(equalTo: tableHeaderView.safeAreaLayoutGuide.trailingAnchor, constant: -16),
        ]
        NSLayoutConstraint.activate(constraints)
        
        activityIndicator.startAnimating()
        onRefreshControlTriggered()
    }
    
    @objc func onRefreshControlTriggered() {
        Task {
            do {
                let response = try await requestPaymentMethods()
                items = response.items
                performUpdates()
            } catch {
                showAlert(message: error.localizedDescription)
            }
            refreshControl?.endRefreshing()
            activityIndicator.stopAnimating()
        }
    }
    
    private func requestPaymentMethods() async throws -> PagedResponse<PaymentMethodTypeConfig> {
        let context = try await contextForRequest()
        let request = GetPaymentMethodTypesRequest()
        request.transactionCurrency = ExamplesKeys.currency
        request.transactionMode = (ExamplesKeys.checkoutMode == .oneOff) ? .oneOff : .recurring
        request.countryCode = ExamplesKeys.countryCode
        request.pageNum = 0
        request.pageSize = 1000
        request.lang = ExamplesKeys.sdkLang
        return try await context.apiClient.getPaymentMethodTypes(request)
    }

    private func contextForRequest() async throws -> PaymentContext {
        if let paymentContext {
            return paymentContext
        }
        let intent: PaymentIntent
        switch ExamplesKeys.checkoutMode {
        case .oneOff, .recurringWithIntent:
            intent = try await storeAPIClient.createPaymentIntent()
        case .recurring:
            guard let customerId = ExamplesKeys.customerId else {
                throw NSError.airwallexError(localizedMessage: "Customer ID is required")
            }
            let clientSecret = try await storeAPIClient.generateClientSecret(
                customerID: customerId,
                apiKey: ExamplesKeys.apiKey?.nilIfEmpty,
                clientID: ExamplesKeys.clientId?.nilIfEmpty
            )
            intent = PaymentIntent(id: "", status: .requiresPaymentMethod, clientSecret: clientSecret)
        }
        let session = Session(
            paymentIntent: intent,
            countryCode: ExamplesKeys.countryCode
        )
        let context = PaymentContext(
            session: session,
            hostViewController: self
        )
        paymentContext = context
        return context
    }
    
    private func performUpdates() {
        var snapshot = NSDiffableDataSourceSnapshot<String, String>()
        snapshot.appendSections([sectionIdentifier])
        snapshot.appendItems(self.items.map({ $0.name }))
        self.dataSource.apply(snapshot)
    }
    
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let methodType = items[indexPath.item]
        let viewController = TextContentViewController(
            infoTitle: methodType.displayName,
            content: descriptionForMethodType(methodType)
        )
        navigationController?.pushViewController(viewController, animated: true)
    }
    
    private func descriptionForMethodType(_ methodType: PaymentMethodTypeConfig) -> String {
        var output = ""
        output += "Payment Method Type:\n"
        output += "- Name: \(methodType.name)\n"
        output += "- Display Name: \(methodType.displayName)\n"
        output += "- Transaction Mode: \(methodType.transactionMode.rawValue)\n"
        output += "- Active: \(methodType.active)\n"
        output += "- Resources-logoURL: \(methodType.resources.logoURL?.absoluteString ?? "N/A")\n"
        output += "- Resources-hasSchema: \(methodType.resources.hasSchema)\n"
        output += "- Has Schema: \(methodType.hasSchema)\n"
        let schemes = methodType.cardSchemes ?? []
        let cardSchemesDescription = schemes.isEmpty ? "N/A" : schemes.map(\.rawValue).joined(separator: ", ")
        output += "- Supported Card Schemes: \(cardSchemesDescription)\n"
        
        return output
    }
    
}
