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
final class ThreeDSViewController: AWXViewController, AWXPageViewTrackable, WKNavigationDelegate, WKUIDelegate {
    var pageName: String { "webview_redirect" }

    let url: URL
    private let returnURLPrefix: String
    private var webHandler: ((String?, Error?) -> Void)?
    private var webView: WKWebView?
    private var didFinish = false

    init(url: URL, returnURLPrefix: String, webHandler: @escaping (String?, Error?) -> Void) {
        self.url = url
        self.returnURLPrefix = returnURLPrefix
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

        let closeImage = UIImage(named: "close", in: .resource(), compatibleWith: nil)?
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
            returnURL: nil,
            error: NSError(
                domain: AWXSDKErrorDomain,
                code: AWXSDKErrorCode.userCancelled.rawValue,
                userInfo: [NSLocalizedDescriptionKey: "3DS has been cancelled by user."]
            ),
            shouldDismiss: true
        )
    }

    /// Delivers the result exactly once and dismisses the presented web view when needed.
    private func finish(returnURL: String?, error: Error?, shouldDismiss: Bool) {
        guard !didFinish else { return }
        didFinish = true
        let handler = webHandler
        webHandler = nil
        guard let handler else { return }
        if shouldDismiss {
            dismiss(animated: true) {
                handler(returnURL, error)
            }
        } else {
            handler(returnURL, error)
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        // The effortless-3DS proxy page redirects to the merchant return URL once
        // authentication is finished. We intercept that navigation and hand the full
        // URL (with its query parameters) back to the service, which reads the result.
        if let url = navigationAction.request.url, url.absoluteString.hasPrefix(returnURLPrefix) {
            finish(returnURL: url.absoluteString, error: nil, shouldDismiss: true)
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        AnalyticsLogger.shared().logError(error, withEventName: "webview_redirect")
        // 102 (frame load interrupted) is expected from the cancelled return-URL navigation.
        if (error as NSError).code == 102 {
            return
        }
        finish(returnURL: nil, error: error, shouldDismiss: true)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        AnalyticsLogger.shared().logError(error, withEventName: "webview_redirect")
        finish(returnURL: nil, error: error, shouldDismiss: true)
    }
}
