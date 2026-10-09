//
//  AWXPaymentConsentResponse.h
//  Airwallex
//
//  Created by Victor Zhu on 2021/3/25.
//  Copyright © 2021 Airwallex. All rights reserved.
//

#import "AWXAPIClient.h"
#import "AWXPage.h"

@class AWXPaymentConsent;

NS_ASSUME_NONNULL_BEGIN

@interface AWXGetPaymentConsentsResponse : AWXResponse<AWXPage>

/**
 Payment consents.
 */
@property (nonatomic, readonly) NSArray<AWXPaymentConsent *> *items;

@end

NS_ASSUME_NONNULL_END
