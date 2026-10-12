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
