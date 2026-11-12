//
//  AWXPaymentintentResponse.h
//  Airwallex
//
//  Created by Victor Zhu on 2020/1/16.
//  Copyright © 2020 Airwallex. All rights reserved.
//

#import "AWXAPIClient.h"
#import "AWXCodable.h"

NS_ASSUME_NONNULL_BEGIN

@class AWXPaymentAttempt, AWXPaymentMethod;

/**
 `AWXAuthenticationData` includes the parameters for 3ds authentication.
 */
@interface AWXAuthenticationData : NSObject<AWXJSONDecodable>

@property (nonatomic, readonly) NSString *action;
@property (nonatomic, readonly) NSString *score;
@property (nonatomic, readonly) NSString *version;

/**
 Granular AVS result (API version 2024-09-27+ replaces card.avs_check).
 */
@property (nonatomic, readonly, nullable) NSString *avsResult;

/**
 Granular CVC result (API version 2024-09-27+ replaces card.cvc_check).
 */
@property (nonatomic, readonly, nullable) NSString *cvcResult;

/**
 Check whether 3ds version is v2.x.
 */
- (BOOL)isThreeDSVersion2;

@end

/**
 `AWXPaymentAttempt` includes the information of payment attempt.
 */
@interface AWXPaymentAttempt : NSObject<AWXJSONDecodable>

/**
 Attempt id.
 */
@property (nonatomic, readonly) NSString *Id;

/**
 Payment amount.
 */
@property (nonatomic, readonly) NSDecimalNumber *amount;

/**
 Payment method.
 */
@property (nonatomic, readonly) AWXPaymentMethod *paymentMethod;

/**
 The status of payment attempt
 */
@property (nonatomic, readonly) NSString *status;

/**
 Captured amount.
 */
@property (nonatomic, readonly) NSDecimalNumber *capturedAmount;

/**
 Refunded amount.
 */
@property (nonatomic, readonly) NSDecimalNumber *refundedAmount;

/**
 3DS authentication data.
 */
@property (nonatomic, readonly) AWXAuthenticationData *authenticationData;

@end

/**
 `AWXGetPaResResponse` includes the 3ds information of payment.
 */
@interface AWXGetPaResResponse : AWXResponse

/**
 PaRes
 */
@property (nonatomic, readonly) NSString *paRes;

@end

NS_ASSUME_NONNULL_END
