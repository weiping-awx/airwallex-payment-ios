//
//  AWXAPIClient.m
//  Airwallex
//
//  Created by Victor Zhu on 2020/1/14.
//  Copyright © 2020 Airwallex. All rights reserved.
//

#import "AWXAPIClient.h"
#import "AWXAPIResponse.h"
#import "AWXUtils.h"
#import "NSObject+Logging.h"

@implementation Airwallex

static BOOL _analyticsEnabled = YES;

static BOOL _localLogFileEnabled = NO;

+ (void)disableAnalytics {
    _analyticsEnabled = NO;
}

+ (void)enableAnalytics {
    _analyticsEnabled = YES;
}

+ (BOOL)analyticsEnabled {
    return _analyticsEnabled;
}

+ (void)enableLocalLogFile {
    _localLogFileEnabled = YES;
}

+ (void)disableLocalLogFile {
    _localLogFileEnabled = NO;
}

+ (BOOL)isLocalLogFileEnabled {
    return _localLogFileEnabled;
}

@end

@implementation AWXRequest

- (NSString *)requestId {
    if (!_requestId) {
        _requestId = NSUUID.UUID.UUIDString;
    }
    return _requestId;
}

- (NSString *)path {
    @throw [NSException exceptionWithName:NSInternalInconsistencyException reason:@"path required" userInfo:nil];
    return nil;
}

- (AWXHTTPMethod)method {
    return AWXHTTPMethodGET;
}

- (NSDictionary *)headers {
    return @{@"Content-Type": @"application/json", @"x-api-version": AIRWALLEX_API_VERSION};
}

- (nullable NSDictionary *)parameters {
    return nil;
}

- (nullable NSData *)postData {
    return nil;
}

- (nullable Class)responseClass {
    [self log:@"responseClass is not overridden, but is not required"];
    return nil;
}

/**
 - Note:
 This event name is automatically retreived from the request class name based on the assumption that the naming follows `AWX****Request` convention,
 e.g. `AWXGetPaymentMethodsRequest` corresponds to the event name `get_payment_methods`.
 If we change the naming rules for these request classes, this method also needs to be updated.
*/
- (NSString *)eventName {
    NSString *requestName = NSStringFromClass([self class]);
    NSString *truncatedName = [[requestName stringByReplacingOccurrencesOfString:@"AWX" withString:@""] stringByReplacingOccurrencesOfString:@"Request" withString:@""];
    return [[truncatedName stringByInsertingBetweenWordsWithString:@"_"] lowercaseString];
}

@end

@implementation AWXResponse

+ (AWXResponse *)parse:(NSData *)data {
    @throw [NSException exceptionWithName:NSInternalInconsistencyException reason:@"parse method require override" userInfo:nil];
    return nil;
}

+ (nullable AWXResponse *)parseError:(NSData *)data {
    NSError *error = nil;
    id json = [NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingMutableContainers error:&error];
    if (json == nil) {
        return nil;
    }
    NSString *message = json[@"message"];
    NSString *code = json[@"code"];
    return [[AWXAPIErrorResponse alloc] initWithMessage:message code:code];
}

@end
