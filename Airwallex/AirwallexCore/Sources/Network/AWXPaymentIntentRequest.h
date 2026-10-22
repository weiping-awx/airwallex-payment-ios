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
@class AWXPaymentConsent;

NS_ASSUME_NONNULL_BEGIN

/**
 `AWXConfirmPaymentIntentRequest` includes all of the parameters needed to confirm payment intent.
 */
@interface AWXConfirmPaymentIntentRequest : AWXRequest

/**
 Return url (only be valid for recurring)
 */
@property (nonatomic, copy, nullable) NSString *returnURL;

/**
 Intent ID.
 */
@property (nonatomic, copy) NSString *intentId;

/**
 Customer ID.
 */
@property (nonatomic, copy, nullable) NSString *customerId;

/**
 Payment method object.
 */
@property (nonatomic, strong, nullable) AWXPaymentMethod *paymentMethod;

/**
 PaymentConsent method object.
 */
@property (nonatomic, strong, nullable) AWXPaymentConsent *paymentConsent;

/**
 Options object.
 */
@property (nonatomic, strong, nullable) AWXPaymentMethodOptions *options;

/**
 Device object.
 */
@property (nonatomic, strong, nullable) AWXDevice *device;

/// object for simplified consent flow
/// info for The associated PaymentConsent to set up along with the PaymentIntent.
@property (nonatomic, strong, nullable) NSDictionary *consentOptions;

@end

/**
 `AWXRetrievePaymentIntentRequest` includes all of the parameters needed to get payment intent.
 */
@interface AWXRetrievePaymentIntentRequest : AWXRequest

/**
 Intent ID.
 */
@property (nonatomic, copy) NSString *intentId;

@end

/**
 `AWXRetrievePaymentIntentRequest` includes all of the parameters needed to get payment intent.
 */
@interface AWXGetPaResRequest : AWXRequest

/**
 PaRes ID.
 */
@property (nonatomic, copy) NSString *paResId;

@end

NS_ASSUME_NONNULL_END
