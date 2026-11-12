//
//  AWXPaymentIntentRequest.m
//  Airwallex
//
//  Created by Victor Zhu on 2020/1/16.
//  Copyright © 2020 Airwallex. All rights reserved.
//

#import "AWXPaymentIntentRequest.h"
#import "AWXAPIClient.h"
#import "AWXConstants.h"
#import "AWXDevice.h"
#import "AWXPaymentIntentResponse.h"
#import "AWXPaymentMethod.h"
#import "AWXPaymentMethodOptions.h"
#import <UIKit/UIKit.h>

@implementation AWXRetrievePaymentIntentRequest

- (NSString *)path {
    return [NSString stringWithFormat:@"/api/v1/pa/payment_intents/%@", self.intentId];
}

- (AWXHTTPMethod)method {
    return AWXHTTPMethodGET;
}

- (Class)responseClass {
    return AWXGetPaymentIntentResponse.class;
}

@end
