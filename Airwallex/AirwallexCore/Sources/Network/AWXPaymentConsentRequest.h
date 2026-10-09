//
//  AWXPaymentConsentRequest.h
//  Airwallex
//
//  Created by Victor Zhu on 2021/3/25.
//  Copyright © 2021 Airwallex. All rights reserved.
//

#import "AWXAPIClient.h"
#import "AWXConstants.h"

NS_ASSUME_NONNULL_BEGIN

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
