//
//  AWX3DSServiceTests.m
//  AirwallexCoreTests
//
//  Created by Weiping Li on 2026/4/2.
//  Copyright © 2026 Airwallex. All rights reserved.
//

#import "AWX3DSService.h"
#import "AWXConstants.h"
#import "AWXPaymentIntentResponse.h"
#import <OCMock/OCMock.h>
#import <XCTest/XCTest.h>

@interface AWX3DSService (Testing)
- (void)handleReturnURL:(nullable NSString *)returnURL error:(nullable NSError *)error;
- (void)retrieveIntent;
@end

@interface AWX3DSServiceTests : XCTestCase

@property (nonatomic, strong) AWX3DSService *service;
@property (nonatomic, strong) id mockDelegate;

@end

@implementation AWX3DSServiceTests

- (void)setUp {
    [super setUp];
    self.service = [AWX3DSService new];
    self.service.intentId = @"int_123";
    self.mockDelegate = OCMStrictProtocolMock(@protocol(AWX3DSServiceDelegate));
    self.service.delegate = self.mockDelegate;
}

- (void)tearDown {
    self.service = nil;
    self.mockDelegate = nil;
    [super tearDown];
}

#pragma mark - present3DSFlowWithNextAction:

- (void)testPresent_withURL_presentsViewController {
    AWXConfirmPaymentNextAction *nextAction = [AWXConfirmPaymentNextAction decodeFromJSON:@{
        @"type": @"redirect_iframe",
        @"method": @"GET",
        @"url": @"https://pci-api.airwallex.com/api/v1/pa/gateway/nl/domain_secure/redirect/start?key=abc"
    }];

    OCMExpect([self.mockDelegate threeDSService:self.service shouldPresentViewController:[OCMArg isKindOfClass:UINavigationController.class]]);

    [self.service present3DSFlowWithNextAction:nextAction];

    OCMVerifyAll(self.mockDelegate);
}

- (void)testPresent_withMissingURL_finishesWithError {
    AWXConfirmPaymentNextAction *nextAction = [AWXConfirmPaymentNextAction decodeFromJSON:@{
        @"type": @"redirect_iframe"
    }];

    OCMExpect([self.mockDelegate threeDSService:self.service
                          didFinishWithResponse:nil
                                          error:[OCMArg checkWithBlock:^BOOL(NSError *error) {
                                              return error != nil && [error.domain isEqualToString:AWXSDKErrorDomain];
                                          }]]);

    [self.service present3DSFlowWithNextAction:nextAction];

    OCMVerifyAll(self.mockDelegate);
}

#pragma mark - handleReturnURL:error:

- (void)testHandleReturnURL_withCancelError_callsDidCancel {
    NSError *cancelError = [NSError errorWithDomain:AWXSDKErrorDomain
                                               code:AWXSDKErrorCodeUserCancelled
                                           userInfo:@{NSLocalizedDescriptionKey: @"3DS has been cancelled by user."}];

    OCMExpect([self.mockDelegate threeDSServiceDidCancel:self.service]);

    [self.service handleReturnURL:nil error:cancelError];

    OCMVerifyAll(self.mockDelegate);
}

- (void)testHandleReturnURL_withOtherError_callsDidFinishWithError {
    NSError *otherError = [NSError errorWithDomain:AWXSDKErrorDomain
                                              code:-1
                                          userInfo:@{NSLocalizedDescriptionKey: @"Unknown issue."}];

    OCMExpect([self.mockDelegate threeDSService:self.service didFinishWithResponse:nil error:otherError]);

    [self.service handleReturnURL:nil error:otherError];

    OCMVerifyAll(self.mockDelegate);
}

- (void)testHandleReturnURL_withErrorCodeInQuery_callsDidFinishWithError {
    NSString *returnURL = @"https://www.airwallex.com/?error_code=three_ds_failed&error_message=Authentication%20failed";

    OCMExpect([self.mockDelegate threeDSService:self.service
                          didFinishWithResponse:nil
                                          error:[OCMArg checkWithBlock:^BOOL(NSError *error) {
                                              return error != nil && [error.localizedDescription isEqualToString:@"Authentication failed"];
                                          }]]);

    [self.service handleReturnURL:returnURL error:nil];

    OCMVerifyAll(self.mockDelegate);
}

- (void)testHandleReturnURL_withSuccessURL_retrievesIntent {
    id partialMock = OCMPartialMock(self.service);
    OCMExpect([partialMock retrieveIntent]);

    [self.service handleReturnURL:@"https://www.airwallex.com/?payment_intent_id=int_123" error:nil];

    OCMVerifyAll(partialMock);
    [partialMock stopMocking];
}

@end
