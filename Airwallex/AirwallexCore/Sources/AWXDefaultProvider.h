//
//  AWXDefaultProvider.h
//  Airwallex
//
//  Created by Victor Zhu on 2021/8/22.
//  Copyright © 2021 Airwallex. All rights reserved.
//

#import "AWXAPIClient.h"
#import "AWXConstants.h"
#import "AWXSession.h"
#import <UIKit/UIKit.h>

@class AWXDefaultProvider, AWXConfirmPaymentIntentResponse;

NS_ASSUME_NONNULL_BEGIN

/**
 A delegate which handles checkout results.
 */
NS_SWIFT_UI_ACTOR
@protocol AWXProviderDelegate<NSObject>

/**
 This method is called when it is doing requesting.

 @param provider The provider handling payment.
 */
- (void)providerDidStartRequest:(AWXDefaultProvider *)provider;

/**
 This method is called when it is completing requesting.

 @param provider The provider handling payment.
 */
- (void)providerDidEndRequest:(AWXDefaultProvider *)provider;

/**
 This method is called when it is generated new payment intent.

 @param provider The provider handling payment.
 @param paymentIntentId The new payment intent id.
 */
- (void)provider:(AWXDefaultProvider *)provider didInitializePaymentIntentId:(NSString *)paymentIntentId;

/**
 This method is called when payment is completed.

 @param provider The provider handling payment.
 @param status The status of payment.
 @param error The error of payment.
 */
- (void)provider:(AWXDefaultProvider *)provider didCompleteWithStatus:(AirwallexPaymentStatus)status error:(nullable NSError *)error;

@optional
/**
 The view controller that any additional UI (e.g. 3DS view, error alert view) will be presented on.
 */
- (UIViewController *)hostViewController;

/**
 This method is called when the next action is required.

 @param provider The provider handling payment.
 @param nextAction The next action.
 */
- (void)provider:(AWXDefaultProvider *)provider shouldHandleNextAction:(AWXConfirmPaymentNextAction *)nextAction;

/**
 This method is called when payment is completed and payment consent id is produced.

 @param provider The provider handling payment.
 @param paymentConsentId The id of payment consent.
 */
- (void)provider:(AWXDefaultProvider *)provider didCompleteWithPaymentConsentId:(NSString *)paymentConsentId;

@end

/**
 A provider which handles payment business.
 */
@interface AWXDefaultProvider : NSObject

/**
 A delegate which handles payment result.
 */
@property (nonatomic, weak, readonly) id<AWXProviderDelegate> delegate;

/**
 A session which includes the detail of payment.
 */
@property (nonatomic, readonly) id<AWXSession> session;

/**
 Original payment method response
 */
@property (nonatomic, readonly, nullable) AWXPaymentMethodType *paymentMethodType;

/**
 A payment method.
 */
@property (nonatomic, readonly, nullable) AWXPaymentMethod *paymentMethod;

/// Payment consent used/generated in payment flow
@property (nonatomic, strong, nullable) AWXPaymentConsent *paymentConsent;
/**
 whether should show this payment directly.
 */
@property (nonatomic) BOOL showPaymentDirectly __deprecated_msg("not used anymore");

/**
 Indicating whether the provider can handle a particular session. Default implementation returns YES. Subclasses can override to
 do additional checks.
 */
+ (BOOL)canHandleSession:(id<AWXSession>)session paymentMethod:(AWXPaymentMethodType *)paymentMethod;

- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)new NS_UNAVAILABLE;
- (instancetype)initWithDelegate:(id<AWXProviderDelegate>)delegate session:(id<AWXSession>)session;
- (instancetype)initWithDelegate:(id<AWXProviderDelegate>)delegate session:(id<AWXSession>)session paymentMethodType:(AWXPaymentMethodType *_Nullable)paymentMethodType;

@end

NS_ASSUME_NONNULL_END
