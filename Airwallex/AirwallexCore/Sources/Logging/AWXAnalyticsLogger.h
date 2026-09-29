//
//  AWXAnalyticsLogger.h
//  Core
//
//  Created by Hector.Huang on 2023/3/14.
//  Copyright © 2023 Airwallex. All rights reserved.
//

#import "AWXConstants.h"
#import <Foundation/Foundation.h>

@class AWXAPIErrorResponse;
@protocol AWXSession;

NS_ASSUME_NONNULL_BEGIN

NS_SWIFT_NAME(AnalyticsLogger)
@interface AWXAnalyticsLogger : NSObject

/// Defaults to `false`, will print all events to console if set to true
@property (nonatomic, assign) BOOL verbose;

+ (instancetype)shared;

/// Creates the tracker for `mode`. Recreates it when analytics is enabled and the mode changes.
- (void)initializeTrackerForMode:(AirwallexSDKMode)mode NS_SWIFT_NAME(initializeTracker(forMode:));

- (void)setAccountID:(nullable NSString *)accountID;

- (void)logPageViewWithName:(NSString *)pageName;

- (void)logPageViewWithName:(NSString *)pageName additionalInfo:(NSDictionary<NSString *, id> *)additionalInfo;

- (void)logPaymentMethodViewWithName:(NSString *)name;

- (void)logPaymentMethodViewWithName:(NSString *)name additionalInfo:(NSDictionary<NSString *, id> *)additionalInfo;

- (void)logErrorWithName:(NSString *)eventName additionalInfo:(NSDictionary<NSString *, id> *)additionalInfo;

- (void)logErrorWithName:(NSString *)eventName
                     url:(NSURL *)url
                response:(AWXAPIErrorResponse *)errorResponse
          additionalInfo:(NSDictionary<NSString *, id> *_Nullable)additionalInfo;

- (void)logError:(NSError *)error withEventName:(NSString *)eventName;

- (void)logActionWithName:(NSString *)actionName;

- (void)logActionWithName:(NSString *)actionName additionalInfo:(NSDictionary<NSString *, id> *)additionalInfo;

- (void)bindSession:(id<AWXSession>)session additionalInfo:(NSDictionary<NSString *, id> *_Nullable)info;

- (void)bindExtraCommonData:(NSDictionary<NSString *, id> *)extraCommonData;

@end

NS_ASSUME_NONNULL_END
