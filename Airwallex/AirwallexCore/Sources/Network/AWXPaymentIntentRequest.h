//
//  AWXPaymentIntentRequest.h
//  Airwallex
//
//  Created by Victor Zhu on 2020/1/16.
//  Copyright © 2020 Airwallex. All rights reserved.
//

#import "AWXAPIClient.h"

@class AWXPaymentMethod;
@class AWXPaymentMethodOptions;
@class AWXDevice;

NS_ASSUME_NONNULL_BEGIN

/**
 `AWXRetrievePaymentIntentRequest` includes all of the parameters needed to get payment intent.
 */
@interface AWXRetrievePaymentIntentRequest : AWXRequest

/**
 Intent ID.
 */
@property (nonatomic, copy) NSString *intentId;

@end

NS_ASSUME_NONNULL_END
