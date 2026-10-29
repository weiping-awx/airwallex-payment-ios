//
//  AWXPaymentMethodOptions.m
//  Airwallex
//
//  Created by Victor Zhu on 2020/1/16.
//  Copyright © 2020 Airwallex. All rights reserved.
//

#import "AWXPaymentMethodOptions.h"

@implementation AWXCardOptions

- (NSDictionary *)encodeToJSON {
    return @{@"auto_capture": @(self.autoCapture)};
}

@end

@implementation AWXPaymentMethodOptions

- (NSDictionary *)encodeToJSON {
    NSMutableDictionary *options = [NSMutableDictionary dictionary];
    if (self.cardOptions) {
        options[@"card"] = [self.cardOptions encodeToJSON];
    }
    return options;
}

@end
