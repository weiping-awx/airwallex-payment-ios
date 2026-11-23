//
//  ThreeDSViewController.swift
//  AirwallexPayment
//
//  Created by Weiping Li on 8/9/26.
//  Copyright © 2026 Airwallex. All rights reserved.
//

#if canImport(AirwallexCore)
import AirwallexCore
#endif
import UIKit
import WebKit

/// Loads the effortless-3DS hosted proxy page (`nextAction.url`) and reports back
/// when navigation reaches `returnURLPrefix`.
final class ThreeDSViewController: UIViewController, WKNavigationDelegate, WKUIDelegate {
    let url: URL
    private let returnURLPrefix: String
    private let analytics: AnalyticsSession
    private var webHandler: ((Result<String, AirwallexError>) -> Void)?
    private var webView: WKWebView?
    private var didFinish = false

    init(
        url: URL,
        returnURLPrefix: String,
        analytics: AnalyticsSession = AnalyticsSession(),
        webHandler: @escaping (Result<String, AirwallexError>) -> Void
    ) {
        self.url = url
        self.returnURLPrefix = returnURLPrefix
        self.analytics = analytics
        self.webHandler = webHandler
        super.init(nibName: nil, bundle: nil)
        isModalInPresentation = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .awxColor(.backgroundPrimary)
        analytics.log(pageView: .webviewRedirect)

        let script = "var meta = document.createElement('meta'); meta.setAttribute('name', 'viewport'); meta.setAttribute('content', 'width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no'); document.getElementsByTagName('head')[0].appendChild(meta);"
        let userScript = WKUserScript(source: script, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
        let userContent = WKUserContentController()
        userContent.addUserScript(userScript)

        let configuration = WKWebViewConfiguration()
        configuration.userContentController = userContent
        let webView = WKWebView(frame: view.bounds, configuration: configuration)
        webView.isMultipleTouchEnabled = false
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(webView)
        self.webView = webView

        let closeImage = UIImage(named: "close", in: .payment, compatibleWith: nil)?
            .withRenderingMode(.alwaysTemplate)
        navigationItem.leftBarButtonItem = UIBarButtonItem(
            image: closeImage,
            style: .plain,
            target: self,
            action: #selector(cancel)
        )

        webView.load(URLRequest(url: url))
    }

    @objc private func cancel() {
        finish(
            .failure(
                AirwallexError(
                    code: .cancelled,
                    message: "3DS has been cancelled by user."
                )
            )
        )
    }

    /// Delivers the result exactly once and dismisses the presented web view when needed.
    private func finish(_ result: Result<String, AirwallexError>) {
        guard !didFinish else { return }
        didFinish = true
        let handler = webHandler
        webHandler = nil
        guard let handler else { return }
        dismiss(animated: true) {
            handler(result)
        }
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        // The effortless-3DS proxy page redirects to the merchant return URL once
        // authentication is finished. We intercept that navigation and hand the full
        // URL (with its query parameters) back to the service, which reads the result.
        if let url = navigationAction.request.url, url.absoluteString.hasPrefix(returnURLPrefix) {
            finish(.success(url.absoluteString))
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        // 102 (frame load interrupted) is expected from the cancelled return-URL navigation.
        if (error as NSError).code == 102 {
            return
        }
        finish(
            .failure(
                AirwallexError(
                    code: .threeDSFailed,
                    message: error.localizedDescription,
                    underlyingError: error
                )
            )
        )
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        finish(
            .failure(
                AirwallexError(
                    code: .threeDSFailed,
                    message: error.localizedDescription,
                    underlyingError: error
                )
            )
        )
    }
}
