//
//  AWXUtils.h
//  Airwallex
//
//  Created by Victor Zhu on 2020/1/16.
//  Copyright © 2020 Airwallex. All rights reserved.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface NSLocale (Utils)

+ (NSLocale *)localeWithCurrency:(NSString *)currency;

@end

@interface NSDecimalNumber (Utils)

- (NSString *)stringWithCurrencyCode:(NSString *)currencyCode;

@end

NS_ASSUME_NONNULL_END
