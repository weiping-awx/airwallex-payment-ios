//
//  AWXConstants.h
//  Airwallex
//
//  Created by Victor Zhu on 2020/2/25.
//  Copyright © 2020 Airwallex. All rights reserved.
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSErrorDomain const AWXSDKErrorDomain;

typedef NS_ENUM(NSInteger, AWXSDKErrorCode) {
    AWXSDKErrorCodeInternalError = -1,
    AWXSDKErrorCodeUserCancelled = NSUserCancelledError
};

NS_ASSUME_NONNULL_END
