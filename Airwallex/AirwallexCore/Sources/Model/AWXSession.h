//
//  AWXSession.h
//  Airwallex
//
//  Created by Victor Zhu on 2021/8/11.
//  Copyright © 2021 Airwallex. All rights reserved.
//

#import "AWXApplePayOptions.h"
#import "AWXConstants.h"
#import "AWXPaymentIntent.h"
#import "AWXPlaceDetails.h"
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/**
 `AWXSession` describes a payment session.

 The SDK provides a concrete implementation (`AirwallexPayment.Session`). Merchants should
 construct `Session` and pass it into the public payment APIs rather than conforming to
 this protocol themselves.
 */
@protocol AWXSession<NSObject>

/**
 The country code.
 */
@property (nonatomic, copy) NSString *countryCode;

/**
 Preferred BCP-47 language identifier for SDK UI.
 */
@property (nonatomic, copy, nullable) NSString *lang;

/**
 The billing address.
 */
@property (nonatomic, strong, nullable) AWXPlaceDetails *billing;

/**
 Specifies the required billing contact fields. Defaults to `AWXRequiredBillingContactFieldName`.
 */
@property (nonatomic, assign) AWXRequiredBillingContactFields requiredBillingContactFields;

/**
 Apple Pay options.
 */
@property (nonatomic, strong, nullable) AWXApplePayOptions *applePayOptions;

/**
 An array of payment method type names to limit the payment methods displayed on the list screen. Only available ones from your Airwallex account will be applied, any other ones will be ignored. Also the order of payment method list will follow the order of this array. API reference: https://www.airwallex.com/docs/api#/Payment_Acceptance/Config/_api_v1_pa_config_payment_method_types/get JSON Object field: items.name
 */
@property (nonatomic, strong, nullable) NSArray<NSString *> *paymentMethods;

/**
 Return URL for redirecting users back to your app after external payment processing.

 This URL is required when payments are processed outside of your app and users need to be redirected back.

 URL Format Guidelines:
 - Use universal links (recommended): https://example.com/
    - Required for wechatpay
 - Custom URL schemes (fallback): yourapp://payment/return
 - Must be registered in your app's URL schemes or Associated Domains

 Note:
 - Universal links are strongly recommended over custom URL schemes for better user experience
 - Can be nil if you only support in-app payment methods (Apple Pay, cards)

 @see https://developer.apple.com/documentation/xcode/defining-a-custom-url-scheme-for-your-app
 @see https://developer.apple.com/documentation/xcode/supporting-universal-links-in-your-app
 */
@property (nonatomic, copy, nullable) NSString *returnURL;

/**
 Whether show stored card.
 */
@property (nonatomic) BOOL hidePaymentConsents;

/**
 The payment intent to handle, if one has already been created.
 */
@property (nonatomic, readonly, nullable) AWXPaymentIntent *paymentIntent;

/**
 Only applicable when payment_method.type is card. If true the payment will be captured immediately after authorization succeeds.
 Default: YES
 */
@property (nonatomic, readonly) BOOL autoCapture;

/**
 Return transaction mode.
 */
@property (nonatomic, readonly) NSString *transactionMode;

/**
 Return customer id
 */
@property (nonatomic, readonly, nullable) NSString *customerId;

/**
 Return currency
 */
@property (nonatomic, readonly) NSString *currency;

/**
 The total amount
 */
@property (nonatomic, readonly) NSDecimalNumber *amount;

/**
 Return payment intent id
 */
@property (nonatomic, readonly, nullable) NSString *paymentIntentId;

/**
 Next trigger by. Used for recurring payments.
 */
@property (nonatomic, readonly) AirwallexNextTriggerByType nextTriggerByType;

/**
 Merchant trigger reason. Used for recurring payments.
 */
@property (nonatomic, readonly) AirwallexMerchantTriggerReason merchantTriggerReason;

/**
 Update payment intent id.
 */
- (void)updateInitialPaymentIntentId:(NSString *)initialPaymentIntentId;

@end

NS_ASSUME_NONNULL_END
