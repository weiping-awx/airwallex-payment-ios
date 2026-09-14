//
//  AWXPaymentConsentRequestTest.m
//  CoreTests
//
//  Created by Hector.Huang on 2022/8/23.
//  Copyright © 2022 Airwallex. All rights reserved.
//

#import "AWXPaymentConsentRequest.h"
#import "AWXConstants.h"
#import "AWXDevice.h"
#import "AWXPaymentConsentResponse.h"
#import "AWXPaymentMethod.h"
#import <XCTest/XCTest.h>

@interface AWXPaymentConsentRequestTest : XCTestCase

@end

@implementation AWXPaymentConsentRequestTest

- (void)testCreatePaymentConsentRequestParameters {
    AWXCreatePaymentConsentRequest *request = [AWXCreatePaymentConsentRequest new];
    request.customerId = @"cus_123";
    request.nextTriggerByType = AirwallexNextTriggerByMerchantType;
    request.merchantTriggerReason = AirwallexMerchantTriggerReasonScheduled;

    XCTAssertEqualObjects(request.parameters[@"customer_id"], @"cus_123");
    XCTAssertEqualObjects(request.parameters[@"next_triggered_by"], @"merchant");
    XCTAssertEqualObjects(request.parameters[@"merchant_trigger_reason"], @"scheduled");
    XCTAssertNotNil(request.parameters[@"request_id"]);
    XCTAssertNil(request.parameters[@"payment_method"]);
    XCTAssertNil(request.parameters[@"currency"]);
    XCTAssertNil(request.parameters[@"terms_of_use"]);
}

- (void)testGetPaymentConsentsRequest {
    NSString *status = @"VERIFIED";
    AWXGetPaymentConsentsRequest *request = [AWXGetPaymentConsentsRequest new];
    request.merchantTriggerReason = AirwallexMerchantTriggerReasonScheduled;
    request.nextTriggeredBy = FormatNextTriggerByType(AirwallexNextTriggerByCustomerType);
    request.status = status;
    XCTAssertEqualObjects(request.path, @"/api/v1/pa/payment_consents");
    XCTAssertEqual(request.method, AWXHTTPMethodGET);
    XCTAssertEqualObjects(request.parameters[@"merchant_trigger_reason"], @"scheduled");
    XCTAssertEqualObjects(request.parameters[@"status"], status);
    XCTAssertEqualObjects(request.parameters[@"next_triggered_by"], @"customer");
    XCTAssertEqual(request.responseClass, AWXGetPaymentConsentsResponse.class);
}

- (void)testVerifyPaymentConsentRequestParameters {
    AWXVerifyPaymentConsentRequest *request = [AWXVerifyPaymentConsentRequest new];

    AWXPaymentMethod *method = [AWXPaymentMethod new];
    method.type = @"paypal";
    method.additionalParams = @{@"flow": @"mobile_app", @"os_type": @"ios"};
    request.paymentMethod = method;
    request.returnURL = @"https://example.com";
    request.currency = @"AUD";

    NSDictionary *paymentMethod = request.parameters[@"payment_method"];
    XCTAssertEqualObjects(paymentMethod[@"type"], @"paypal");
    XCTAssertEqualObjects(paymentMethod[@"paypal"], (@{@"flow": @"mobile_app", @"os_type": @"ios"}));
    XCTAssertEqualObjects(request.parameters[@"return_url"], @"https://example.com");
    XCTAssertNotNil(request.parameters[@"request_id"]);
    XCTAssertNil(request.parameters[@"verification_options"]);

    AWXDevice *device = [AWXDevice new];
    device.deviceId = @"abcd";
    request.device = device;
    XCTAssertEqualObjects(request.parameters[@"device_data"], device.encodeToJSON);
}

- (void)testVerifyPaymentConsentRequestWeChatVerificationOptions {
    AWXVerifyPaymentConsentRequest *request = [AWXVerifyPaymentConsentRequest new];
    AWXPaymentMethod *method = [AWXPaymentMethod new];
    method.type = AWXWeChatPayKey;
    method.additionalParams = @{@"flow": @"mobile_app", @"os_type": @"ios"};
    request.paymentMethod = method;
    request.currency = @"AUD";

    XCTAssertEqualObjects(request.parameters[@"verification_options"], @{AWXWeChatPayKey: @{@"currency": @"AUD"}});
}

- (void)testVerifyPaymentConsentRequestApplePayVerificationOptions {
    AWXVerifyPaymentConsentRequest *request = [AWXVerifyPaymentConsentRequest new];
    AWXPaymentMethod *method = [AWXPaymentMethod new];
    method.type = AWXApplePayKey;
    NSDictionary *dict = @{@"data": @"test", @"signature": @"abc"};
    method.additionalParams = dict;
    request.paymentMethod = method;
    request.currency = @"AUD";

    NSDictionary *expected = @{AWXApplePayKey: @{@"currency": @"AUD"}};
    XCTAssertEqualObjects(request.parameters[@"verification_options"], expected);
    XCTAssertEqualObjects(request.parameters[@"payment_method"][@"applepay"], dict);
}

@end
