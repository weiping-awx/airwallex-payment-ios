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
#import "AWXPaymentMethodOptions.h"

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
    parameters[@"currency"] = self.currency;
    parameters[@"requires_cvc"] = [NSNumber numberWithBool:self.requiresCVC];
    parameters[@"next_triggered_by"] = FormatNextTriggerByType(self.nextTriggerByType);
    NSString *merchantTriggerReasonString = FormatMerchantTriggerReason(self.merchantTriggerReason);
    if (merchantTriggerReasonString) {
        parameters[@"merchant_trigger_reason"] = merchantTriggerReasonString;
    }
    NSMutableDictionary *paymentParams = @{}.mutableCopy;
    if (self.paymentMethod.Id) {
        paymentParams[@"id"] = self.paymentMethod.Id;
    }
    if (self.paymentMethod.type) {
        paymentParams[@"type"] = self.paymentMethod.type;
        paymentParams[self.paymentMethod.type] = self.paymentMethod.additionalParams;
    }
    if (paymentParams.allKeys) {
        [parameters addEntriesFromDictionary:@{
            @"payment_method": paymentParams
        }];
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
    if (self.returnURL) {
        parameters[@"return_url"] = self.returnURL;
    }

    // API version 2024-02-22+ (aligned with checkout-ui `useVerifyConsentByCard`):
    // card fields (cvc, three_ds, cryptogram, external_three_ds) move out of
    // `verification_options.card` into the top-level `payment_method.card`;
    // `verification_options.card` retains only the currency. `request_id` is not
    // accepted by the verify endpoint and is no longer sent.
    NSMutableDictionary *verificationValue = [NSMutableDictionary dictionary];
    if (self.options.card) {
        if (self.currency) {
            verificationValue[@"currency"] = self.currency;
        }
        parameters[@"payment_method"] = self.options.encodeToJSON;
    } else if ([self.options.type isEqualToString:AWXApplePayKey]) {
        if (self.amount) {
            verificationValue[@"amount"] = self.amount.stringValue;
        }
        if (self.currency) {
            verificationValue[@"currency"] = self.currency;
        }
    }
    parameters[@"verification_options"] = @{
        self.options.type: verificationValue
    };

    if (self.device) {
        parameters[@"device_data"] = [self.device encodeToJSON];
    }
    parameters[@"integration_data"] = @{@"type": @"mobile_sdk",
                                        @"version": [NSString stringWithFormat:@"ios-%@-%@", @"release", AIRWALLEX_VERSION]};
    return parameters;
}

- (Class)responseClass {
    return AWXVerifyPaymentConsentResponse.class;
}

@end

@implementation AWXRetrievePaymentConsentRequest

- (NSString *)path {
    return [NSString stringWithFormat:@"/api/v1/pa/payment_consents/%@", self.consentId];
}

- (AWXHTTPMethod)method {
    return AWXHTTPMethodGET;
}

- (Class)responseClass {
    return AWXCreatePaymentConsentResponse.class;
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
