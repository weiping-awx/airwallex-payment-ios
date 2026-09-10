//
//  AWXTestUtils.m
//  AirwallexTests
//
//  Created by Victor Zhu on 2020/3/30.
//  Copyright © 2020 Airwallex. All rights reserved.
//

#import "AWXTestUtils.h"
#import "AWXConstants.h"
#import "AWXPaymentIntent.h"
#import "AWXPlaceDetails.h"

@implementation AWXTestUtils

+ (NSBundle *)testBundle {
    return [NSBundle bundleForClass:[AWXTestUtils class]];
}

+ (nullable NSData *)dataFromJsonFile:(NSString *)filename {
    NSBundle *bundle = [self testBundle];
    NSString *path = [bundle pathForResource:filename ofType:@"json"];

    if (!path) {
        return nil;
    }

    NSError *error = nil;
    NSString *jsonString = [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:&error];

    if (!jsonString) {
        return nil;
    }

    return [jsonString dataUsingEncoding:NSUTF8StringEncoding];
}

+ (NSDictionary *)jsonNamed:(NSString *)name {
    NSData *data = [self dataFromJsonFile:name];
    if (data != nil) {
        return [NSJSONSerialization JSONObjectWithData:data options:kNilOptions error:nil];
    }
    return nil;
}

@end

@implementation AWXFakeSession

- (instancetype)init {
    self = [super init];
    if (self) {
        _countryCode = @"AU";
        _requiredBillingContactFields = AWXRequiredBillingContactFieldName;
        _autoCapture = YES;
        _transactionMode = AWXPaymentTransactionModeOneOff;
        _currency = @"AUD";
        _amount = [NSDecimalNumber one];
        _nextTriggerByType = AirwallexNextTriggerByCustomerType;
        _merchantTriggerReason = AirwallexMerchantTriggerReasonUndefined;
    }
    return self;
}

- (void)updateInitialPaymentIntentId:(NSString *)initialPaymentIntentId {
    self.paymentIntentId = initialPaymentIntentId;
}

+ (instancetype)oneOffSession {
    AWXFakeSession *session = [AWXFakeSession new];
    session.transactionMode = AWXPaymentTransactionModeOneOff;
    session.autoCapture = YES;
    AWXPaymentIntent *intent = [AWXPaymentIntent new];
    intent.Id = @"int_123";
    intent.currency = @"AUD";
    intent.amount = [NSDecimalNumber one];
    intent.customerId = @"cus_123";
    session.paymentIntent = intent;
    session.paymentIntentId = intent.Id;
    session.customerId = intent.customerId;
    session.currency = intent.currency;
    session.amount = intent.amount;
    return session;
}

+ (instancetype)recurringSession {
    AWXFakeSession *session = [AWXFakeSession new];
    session.transactionMode = AWXPaymentTransactionModeRecurring;
    session.amount = [NSDecimalNumber zero];
    session.currency = @"AUD";
    session.customerId = @"cus_123";
    session.nextTriggerByType = AirwallexNextTriggerByCustomerType;
    session.merchantTriggerReason = AirwallexMerchantTriggerReasonUndefined;
    return session;
}

+ (instancetype)recurringWithIntentSession {
    AWXFakeSession *session = [AWXFakeSession oneOffSession];
    session.transactionMode = AWXPaymentTransactionModeRecurring;
    session.nextTriggerByType = AirwallexNextTriggerByCustomerType;
    session.merchantTriggerReason = AirwallexMerchantTriggerReasonUndefined;
    return session;
}

@end
