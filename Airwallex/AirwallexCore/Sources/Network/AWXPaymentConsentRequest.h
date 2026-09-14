//
//  AWXPaymentConsentRequest.h
//  Airwallex
//
//  Created by Victor Zhu on 2021/3/25.
//  Copyright © 2021 Airwallex. All rights reserved.
//

#import "AWXAPIClient.h"
#import "AWXConstants.h"

@class AWXPaymentMethod;
@class AWXDevice;
@class AWXPaymentConsent;

NS_ASSUME_NONNULL_BEGIN

/**
 `AWXCreatePaymentConsentRequest` includes the request of creating payment consent.
 */
@interface AWXCreatePaymentConsentRequest : AWXRequest

/**
 Customer ID.
 */
@property (nonatomic, copy, nullable) NSString *customerId;

/**
 Next trigger By type.
 */
@property (nonatomic, assign) AirwallexNextTriggerByType nextTriggerByType;

/**
 Merchant trigger reason
 */
@property (nonatomic, assign) AirwallexMerchantTriggerReason merchantTriggerReason;

@end

/**
 `AWXVerifyPaymentConsentRequest` includes the request of verifying payment consent.
 */
@interface AWXVerifyPaymentConsentRequest : AWXRequest

/**
 A currency code.
 */
@property (nonatomic, copy) NSString *currency;

/**
 Return url.
 */
@property (nonatomic, copy, nullable) NSString *returnURL;
/**
 Payment method object. Serialized as top-level `payment_method`.
 */
@property (nonatomic, strong, nullable) AWXPaymentMethod *paymentMethod;
/**
 Payment consent object.
 */
@property (nonatomic, strong, nullable) AWXPaymentConsent *consent;
/**
 Device object.
 */
@property (nonatomic, strong, nullable) AWXDevice *device;

@end

/**
 `AWXGetPaymentConsentsRequest` includes the request of payment consents.
 */
@interface AWXGetPaymentConsentsRequest : AWXRequest

/**
 Customer ID.
 */
@property (nonatomic, copy) NSString *customerId;

/**
 Consent status.
 */
@property (nonatomic, copy, nullable) NSString *status;

/**
 Next trigger By type.
 */
@property (nonatomic, copy, nullable) NSString *nextTriggeredBy;

/**
 Merchant trigger reason
 */
@property (nonatomic) AirwallexMerchantTriggerReason merchantTriggerReason;

/**
 Page number starting from 0.
 */
@property (nonatomic) NSInteger pageNum;

/**
 Number of payment methods to be listed per page.
 */
@property (nonatomic) NSInteger pageSize;

@end

NS_ASSUME_NONNULL_END
