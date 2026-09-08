//
//  AWX3DSViewController.h
//  Card
//
//  Created by Victor Zhu on 2022/1/5.
//  Copyright © 2022 Airwallex. All rights reserved.
//

#import "AWXPageViewTrackable.h"
#import "AWXViewController.h"

NS_ASSUME_NONNULL_BEGIN

/// Called when the hosted 3DS page finishes. `returnURL` is the full return URL the
/// proxy page redirects to (carrying query params such as `payment_intent_id`,
/// `error_code`, `error_message`); `error` is set when the web view failed or the
/// shopper cancelled.
typedef void (^AWXWebHandler)(NSString *_Nullable returnURL, NSError *_Nullable error);

@interface AWX3DSViewController : AWXViewController<AWXPageViewTrackable>

/// Loads the effortless-3DS hosted proxy page (`next_action.url`) and reports back when
/// navigation reaches `returnURLPrefix`.
- (instancetype)initWithURL:(NSURL *)url
             returnURLPrefix:(NSString *)returnURLPrefix
                  webHandler:(AWXWebHandler)webHandler;

- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)new NS_UNAVAILABLE;
- (nullable instancetype)initWithCoder:(NSCoder *)aDecoder NS_UNAVAILABLE;
- (instancetype)initWithNibName:(nullable NSString *)nibNameOrNil
                         bundle:(nullable NSBundle *)nibBundleOrNil NS_UNAVAILABLE;

@end

NS_ASSUME_NONNULL_END
