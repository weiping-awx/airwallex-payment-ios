//
//  AWXDefaultProvider.m
//  Airwallex
//
//  Created by Victor Zhu on 2021/8/22.
//  Copyright © 2021 Airwallex. All rights reserved.
//

#import "AWXDefaultProvider.h"
#import "AWXAnalyticsLogger.h"
#import "AWXDevice.h"
#import "AWXPaymentConsent.h"
#import "AWXPaymentConsentRequest.h"
#import "AWXPaymentConsentResponse.h"
#import "AWXPaymentIntentRequest.h"
#import "AWXPaymentIntentResponse.h"
#import "AWXPaymentMethodOptions.h"
#import "AWXPaymentMethodRequest.h"
#import "AWXPaymentMethodResponse.h"
#import "AWXSession.h"
#import "NSObject+Logging.h"

@interface AWXDefaultProvider ()

@property (nonatomic, weak, readwrite) id<AWXProviderDelegate> delegate;
@property (nonatomic, strong, readwrite) id<AWXSession> session;
@property (nonatomic, strong, readwrite, nullable) AWXPaymentMethod *paymentMethod;
@property (nonatomic, strong) NSString *paymentIntentId;

@end

@implementation AWXDefaultProvider

+ (BOOL)canHandleSession:(id<AWXSession>)session paymentMethod:(AWXPaymentMethodType *)paymentMethod {
    return paymentMethod.name != AWXCardKey &&
           paymentMethod.name != AWXApplePayKey &&
           paymentMethod.hasSchema;
}

- (instancetype)initWithDelegate:(id<AWXProviderDelegate>)delegate session:(id<AWXSession>)session {
    return [self initWithDelegate:delegate session:session paymentMethodType:nil];
}

- (instancetype)initWithDelegate:(id<AWXProviderDelegate>)delegate session:(id<AWXSession>)session paymentMethodType:(AWXPaymentMethodType *)paymentMethodType {
    self = [super init];
    if (self) {
        _delegate = delegate;
        _session = session;
        if (paymentMethodType) {
            _paymentMethodType = paymentMethodType;
            AWXPaymentMethod *paymentMethod = [AWXPaymentMethod new];
            paymentMethod.type = paymentMethodType.name;
            _paymentMethod = paymentMethod;
        }
    }
    return self;
}

@end
