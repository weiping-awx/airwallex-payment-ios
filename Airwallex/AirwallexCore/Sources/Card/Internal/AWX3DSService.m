//
//  AWX3DSService.m
//  Card
//
//  Created by Victor Zhu on 2021/12/2.
//  Copyright © 2021 Airwallex. All rights reserved.
//

#import "AWX3DSService.h"
#import "AWX3DSViewController.h"
#import "AWXAPIClient.h"
#import "AWXConstants.h"
#import "AWXPaymentIntentResponse.h"
#import <UIKit/UIKit.h>

/// Retrieves the finalised PaymentIntent after effortless 3DS completes.
/// Uses GET /payment_intents/{id} but parses into an AWXConfirmPaymentIntentResponse
/// so the result flows back through the existing provider completion path.
@interface AWX3DSRetrieveIntentRequest : AWXRequest
@property (nonatomic, copy) NSString *intentId;
@end

@implementation AWX3DSRetrieveIntentRequest

- (NSString *)path {
    return [NSString stringWithFormat:@"/api/v1/pa/payment_intents/%@", self.intentId];
}

- (AWXHTTPMethod)method {
    return AWXHTTPMethodGET;
}

- (Class)responseClass {
    return AWXConfirmPaymentIntentResponse.class;
}

@end

@implementation AWX3DSService

- (instancetype)init {
    self = [super init];
    if (self) {
    }
    return self;
}

- (void)present3DSFlowWithNextAction:(AWXConfirmPaymentNextAction *)nextAction {
    NSURL *url = nextAction.url.length > 0 ? [NSURL URLWithString:nextAction.url] : nil;
    if (!url) {
        [self.delegate threeDSService:self
                didFinishWithResponse:nil
                                error:[NSError errorWithDomain:AWXSDKErrorDomain code:AWXSDKErrorCodeInternalError userInfo:@{NSLocalizedDescriptionKey: @"Missing 3DS redirect URL."}]];
        return;
    }

    __weak __typeof(self) weakSelf = self;
    AWX3DSViewController *webViewController = [[AWX3DSViewController alloc] initWithURL:url
                                                                       returnURLPrefix:AWXThreeDSReturnURL
                                                                            webHandler:^(NSString *_Nullable returnURL, NSError *_Nullable error) {
                                                                                [weakSelf handleReturnURL:returnURL error:error];
                                                                            }];
    UINavigationController *navigationController = [[UINavigationController alloc] initWithRootViewController:webViewController];
    [self.delegate threeDSService:self shouldPresentViewController:navigationController];
}

/// Handles the return URL the hosted 3DS page redirects to once authentication finishes.
- (void)handleReturnURL:(nullable NSString *)returnURL error:(nullable NSError *)error {
    if (error) {
        if ([error.domain isEqualToString:AWXSDKErrorDomain] && error.code == AWXSDKErrorCodeUserCancelled) {
            [self.delegate threeDSServiceDidCancel:self];
        } else {
            [self.delegate threeDSService:self didFinishWithResponse:nil error:error];
        }
        return;
    }

    // The proxy page appends an error_code / error_message (or error / message) to the
    // return URL when authentication or authorization fails; otherwise it is a success.
    NSURLComponents *components = [NSURLComponents componentsWithString:returnURL ?: @""];
    NSString *errorCode;
    NSString *errorMessage;
    for (NSURLQueryItem *item in components.queryItems) {
        if ([item.name isEqualToString:@"error_code"] || [item.name isEqualToString:@"error"]) {
            errorCode = item.value;
        } else if ([item.name isEqualToString:@"error_message"] || [item.name isEqualToString:@"message"]) {
            errorMessage = item.value;
        }
    }

    if (errorCode.length > 0) {
        NSError *resultError = [NSError errorWithDomain:AWXSDKErrorDomain
                                                  code:AWXSDKErrorCodeInternalError
                                              userInfo:@{NSLocalizedDescriptionKey: errorMessage.length > 0 ? errorMessage : errorCode}];
        [self.delegate threeDSService:self didFinishWithResponse:nil error:resultError];
        return;
    }

    [self retrieveIntent];
}

/// Fetches the finalised PaymentIntent so the provider can report the terminal status.
- (void)retrieveIntent {
    AWXAPIClient *client = [[AWXAPIClient alloc] initWithConfiguration:[AWXAPIClientConfiguration sharedConfiguration]];

    AWX3DSRetrieveIntentRequest *request = [AWX3DSRetrieveIntentRequest new];
    request.intentId = self.intentId;

    __weak __typeof(self) weakSelf = self;
    [client send:request
        withCompletionHandler:^(AWXResponse *_Nullable response, NSError *_Nullable error) {
            __strong __typeof(weakSelf) strongSelf = weakSelf;
            if (error) {
                [strongSelf.delegate threeDSService:strongSelf didFinishWithResponse:nil error:error];
                return;
            }
            [strongSelf.delegate threeDSService:strongSelf didFinishWithResponse:(AWXConfirmPaymentIntentResponse *)response error:nil];
        }];
}

@end
