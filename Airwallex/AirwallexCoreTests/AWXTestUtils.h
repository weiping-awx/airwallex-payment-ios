//
//  AWXTestUtils.h
//  AirwallexTests
//
//  Created by Victor Zhu on 2020/3/30.
//  Copyright © 2020 Airwallex. All rights reserved.
//

#import "AWXAPIClient.h"
#import "AWXSession.h"
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface AWXTestUtils : NSObject

+ (NSDictionary *)jsonNamed:(NSString *)name;

@end

/// Test double that conforms to `AWXSession`.
@interface AWXFakeSession : NSObject<AWXSession>

@property (nonatomic, copy) NSString *countryCode;
@property (nonatomic, copy, nullable) NSString *lang;
@property (nonatomic, strong, nullable) AWXPlaceDetails *billing;
@property (nonatomic, assign) AWXRequiredBillingContactFields requiredBillingContactFields;
@property (nonatomic, strong, nullable) AWXApplePayOptions *applePayOptions;
@property (nonatomic, strong, nullable) NSArray<NSString *> *paymentMethods;
@property (nonatomic, copy, nullable) NSString *returnURL;
@property (nonatomic) BOOL hidePaymentConsents;
@property (nonatomic, strong, nullable) AWXPaymentIntent *paymentIntent;
@property (nonatomic) BOOL autoCapture;
@property (nonatomic) AirwallexNextTriggerByType nextTriggerByType;
@property (nonatomic) AirwallexMerchantTriggerReason merchantTriggerReason;

@property (nonatomic, copy) NSString *transactionMode;
@property (nonatomic, copy, nullable) NSString *customerId;
@property (nonatomic, copy) NSString *currency;
@property (nonatomic, copy) NSDecimalNumber *amount;
@property (nonatomic, copy, nullable) NSString *paymentIntentId;

+ (instancetype)oneOffSession;
+ (instancetype)recurringSession;
+ (instancetype)recurringWithIntentSession;

@end

NS_ASSUME_NONNULL_END
