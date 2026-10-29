//
//  AWXPaymentMethodOptions.h
//  Airwallex
//
//  Created by Victor Zhu on 2020/1/16.
//  Copyright © 2020 Airwallex. All rights reserved.
//

#import "AWXCodable.h"
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/**
 `AWXCardOptions` includes the options of card.
 */
@interface AWXCardOptions : NSObject<AWXJSONEncodable>

/**
 Should capture automatically when confirm. Default to false. The payment intent will be captured automatically if it is true, and authorized only if it is false.
 */
@property (nonatomic, assign) BOOL autoCapture;

@end

/**
 `AWXPaymentMethodOptions` includes the information of payment method options
 */
@interface AWXPaymentMethodOptions : NSObject<AWXJSONEncodable>

/**
 The options for card.
 */
@property (nonatomic, strong, nullable) AWXCardOptions *cardOptions;

@end

NS_ASSUME_NONNULL_END
