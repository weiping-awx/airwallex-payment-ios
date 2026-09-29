//
//  AWXAPIClient.h
//  Airwallex
//
//  Created by Victor Zhu on 2020/1/14.
//  Copyright © 2020 Airwallex. All rights reserved.
//

#import "AWXConstants.h"
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/**
 `Airwallex` contains the base configuration the SDK needs.
 */
@interface Airwallex : NSObject

+ (instancetype)new NS_UNAVAILABLE;
- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)allocWithZone:(struct _NSZone *)zone NS_UNAVAILABLE;

/**
 Disable analytics.
 */
+ (void)disableAnalytics;

/**
 enable analytics.
 */
+ (void)enableAnalytics;

/**
 Get whether analytics is enabled, by default it's turned on.
 */
+ (BOOL)analyticsEnabled;

/**
 Enable local log file.
 */
+ (void)enableLocalLogFile;

/**
 Disable local log file.
 */
+ (void)disableLocalLogFile;

/**
 Get whether local Log file is enabled, by default it's turned off.
 */
+ (BOOL)isLocalLogFileEnabled;

@end

/**
 Http request
 */
typedef enum : NSUInteger {
    AWXHTTPMethodGET,
    AWXHTTPMethodPOST,
} AWXHTTPMethod;

@interface AWXRequest : NSObject

/// lazy initialized UUID
@property (nonatomic, copy) NSString *requestId;

- (NSString *)path;
- (AWXHTTPMethod)method;
- (nullable NSDictionary *)parameters;
- (nullable NSData *)postData;
- (nullable Class)responseClass;
- (NSDictionary *)headers;
- (NSString *)eventName;

@end

@interface AWXResponse : NSObject

+ (AWXResponse *)parse:(NSData *)data;
+ (nullable AWXResponse *)parseError:(NSData *)data;

@end

NS_ASSUME_NONNULL_END
