//
//  AWX3DSViewController.m
//  Card
//
//  Created by Victor Zhu on 2022/1/5.
//  Copyright © 2022 Airwallex. All rights reserved.
//

#import "AWX3DSViewController.h"
#import "AWXAnalyticsLogger.h"
#import "AWXConstants.h"
#import "AWXUtils.h"
#import <WebKit/WebKit.h>

@interface AWX3DSViewController ()<WKNavigationDelegate, WKUIDelegate>

@property (nonatomic, strong) WKWebView *webView;
@property (nonatomic, strong) NSURL *url;
@property (nonatomic, strong) NSString *returnURLPrefix;
@property (nonatomic, strong, nullable) AWXWebHandler webHandler;
@property (nonatomic, assign) BOOL didFinish;

@end

@implementation AWX3DSViewController

- (NSString *)pageName {
    return @"webview_redirect";
}

- (instancetype)initWithURL:(NSURL *)url
             returnURLPrefix:(NSString *)returnURLPrefix
                  webHandler:(AWXWebHandler)webHandler {
    if (self = [super initWithNibName:nil bundle:nil]) {
        _url = url;
        _returnURLPrefix = returnURLPrefix;
        _webHandler = webHandler;
        if (@available(iOS 13.0, *)) {
            self.modalInPresentation = YES;
        }
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    NSString *script = @"var meta = document.createElement('meta'); meta.setAttribute('name', 'viewport'); meta.setAttribute('content', 'width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no'); document.getElementsByTagName('head')[0].appendChild(meta);";
    WKUserScript *userScript = [[WKUserScript alloc] initWithSource:script injectionTime:WKUserScriptInjectionTimeAtDocumentEnd forMainFrameOnly:YES];
    WKUserContentController *userContent = [[WKUserContentController alloc] init];
    [userContent addUserScript:userScript];

    WKWebViewConfiguration *configuration = [WKWebViewConfiguration new];
    configuration.userContentController = userContent;
    configuration.preferences.javaScriptEnabled = YES;
    WKWebView *webView = [[WKWebView alloc] initWithFrame:self.view.bounds configuration:configuration];
    webView.multipleTouchEnabled = NO;
    webView.navigationDelegate = self;
    webView.UIDelegate = self;
    webView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:webView];
    self.webView = webView;

    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithImage:[[UIImage imageNamed:@"close" inBundle:[NSBundle resourceBundle]] imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate] style:UIBarButtonItemStylePlain target:self action:@selector(cancel:)];

    [self.webView loadRequest:[NSURLRequest requestWithURL:self.url]];
}

- (void)cancel:(id)sender {
    [self finishWithReturnURL:nil
                        error:[NSError errorWithDomain:AWXSDKErrorDomain code:AWXSDKErrorCodeUserCancelled userInfo:@{NSLocalizedDescriptionKey: @"3DS has been cancelled by user."}]
                      dismiss:YES];
}

/// Delivers the result exactly once and dismisses the presented web view when needed.
- (void)finishWithReturnURL:(nullable NSString *)returnURL error:(nullable NSError *)error dismiss:(BOOL)dismiss {
    if (self.didFinish) {
        return;
    }
    self.didFinish = YES;
    AWXWebHandler handler = self.webHandler;
    if (!handler) {
        return;
    }
    if (dismiss) {
        [self dismissViewControllerAnimated:YES
                                 completion:^{
                                     handler(returnURL, error);
                                 }];
    } else {
        handler(returnURL, error);
    }
}

#pragma mark - WKNavigationDelegate

- (void)webView:(WKWebView *)webView decidePolicyForNavigationAction:(WKNavigationAction *)navigationAction decisionHandler:(void (^)(WKNavigationActionPolicy))decisionHandler {
    NSURL *url = navigationAction.request.URL;
    // The effortless-3DS proxy page redirects to the merchant return URL once
    // authentication is finished. We intercept that navigation and hand the full
    // URL (with its query parameters) back to the service, which reads the result.
    if (url && [url.absoluteString hasPrefix:self.returnURLPrefix]) {
        [self finishWithReturnURL:url.absoluteString error:nil dismiss:YES];
        decisionHandler(WKNavigationActionPolicyCancel);
        return;
    }
    decisionHandler(WKNavigationActionPolicyAllow);
}

- (void)webView:(WKWebView *)webView didFailProvisionalNavigation:(null_unspecified WKNavigation *)navigation withError:(NSError *)error {
    [[AWXAnalyticsLogger shared] logError:error withEventName:@"webview_redirect"];
    // 102 (frame load interrupted) is expected from the cancelled return-URL navigation.
    if (error.code == 102) {
        return;
    }
    [self finishWithReturnURL:nil error:error dismiss:YES];
}

- (void)webView:(WKWebView *)webView didFailNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    [[AWXAnalyticsLogger shared] logError:error withEventName:@"webview_redirect"];
    [self finishWithReturnURL:nil error:error dismiss:YES];
}

@end
