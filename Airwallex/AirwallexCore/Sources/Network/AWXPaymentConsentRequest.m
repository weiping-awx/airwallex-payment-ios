//
//  AWXPaymentConsentRequest.m
//  Airwallex
//
//  Created by Victor Zhu on 2021/3/25.
//  Copyright © 2021 Airwallex. All rights reserved.
//

#import "AWXPaymentConsentRequest.h"
#import "AWXConstants.h"
#import "AWXDevice.h"
#import "AWXPaymentConsent.h"
#import "AWXPaymentConsentResponse.h"
#import "AWXPaymentMethod.h"

@implementation AWXCreatePaymentConsentRequest

- (NSString *)path {
    return [NSString stringWithFormat:@"/api/v1/pa/payment_consents/create"];
}

- (AWXHTTPMethod)method {
    return AWXHTTPMethodPOST;
}

- (nullable NSDictionary *)parameters {
    NSMutableDictionary *parameters = [NSMutableDictionary dictionary];
    parameters[@"request_id"] = self.requestId;
    parameters[@"customer_id"] = self.customerId;
    parameters[@"next_triggered_by"] = FormatNextTriggerByType(self.nextTriggerByType);
    NSString *merchantTriggerReasonString = FormatMerchantTriggerReason(self.merchantTriggerReason);
    if (merchantTriggerReasonString) {
        parameters[@"merchant_trigger_reason"] = merchantTriggerReasonString;
    }
    return parameters;
}

- (Class)responseClass {
    return AWXCreatePaymentConsentResponse.class;
}

@end

@implementation AWXVerifyPaymentConsentRequest

- (NSString *)path {
    return [NSString stringWithFormat:@"/api/v1/pa/payment_consents/%@/verify", self.consent.Id];
}

- (AWXHTTPMethod)method {
    return AWXHTTPMethodPOST;
}

- (nullable NSDictionary *)parameters {
    NSMutableDictionary *parameters = [NSMutableDictionary dictionary];
    parameters[@"request_id"] = self.requestId;
    if (self.returnURL) {
        parameters[@"return_url"] = self.returnURL;
    }
    if (self.paymentMethod) {
        parameters[@"payment_method"] = [self.paymentMethod encodeToJSON];
    }

    NSDictionary *verificationOptions = [self verificationOptions];
    if (verificationOptions.count > 0) {
        parameters[@"verification_options"] = verificationOptions;
    }

    if (self.device) {
        parameters[@"device_data"] = [self.device encodeToJSON];
    }
    parameters[@"integration_data"] = @{@"type": @"mobile_sdk",
                                        @"version": [NSString stringWithFormat:@"ios-%@-%@", @"release", AIRWALLEX_VERSION]};
    return parameters;
}

- (NSDictionary *)verificationOptions {
    NSString *type = self.paymentMethod.type;
    if ([type isEqualToString:AWXWeChatPayKey]) {
        return @{AWXWeChatPayKey: @{@"currency": self.currency}};
    }
    if ([type isEqualToString:AWXCardKey]) {
        NSMutableDictionary *cardParams = [NSMutableDictionary dictionary];
        cardParams[@"currency"] = self.currency;
        return @{AWXCardKey: cardParams};
    }
    if ([type isEqualToString:AWXApplePayKey]) {
        return @{AWXApplePayKey: @{@"currency": self.currency}};
    }
    return @{};
}

- (Class)responseClass {
    return AWXVerifyPaymentConsentResponse.class;
}

@end

@implementation AWXGetPaymentConsentsRequest

- (NSString *)path {
    return @"/api/v1/pa/payment_consents";
}

- (AWXHTTPMethod)method {
    return AWXHTTPMethodGET;
}

- (NSDictionary *)parameters {
    NSMutableDictionary *parameters = [NSMutableDictionary dictionary];
    parameters[@"customer_id"] = self.customerId;
    parameters[@"page_num"] = @(self.pageNum);
    parameters[@"page_size"] = @(self.pageSize);
    NSString *merchantTriggerReasonString = FormatMerchantTriggerReason(self.merchantTriggerReason);
    if (merchantTriggerReasonString) {
        parameters[@"merchant_trigger_reason"] = merchantTriggerReasonString;
    }
    if (self.nextTriggeredBy) {
        parameters[@"next_triggered_by"] = self.nextTriggeredBy;
    }
    if (self.status) {
        parameters[@"status"] = self.status;
    }
    return parameters;
}

- (Class)responseClass {
    return AWXGetPaymentConsentsResponse.class;
}

@end
