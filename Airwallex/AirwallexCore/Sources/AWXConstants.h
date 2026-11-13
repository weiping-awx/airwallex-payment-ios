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

typedef NSString *AWXCardBrand NS_TYPED_ENUM;
extern AWXCardBrand const AWXCardBrandVisa;
extern AWXCardBrand const AWXCardBrandAmex;
extern AWXCardBrand const AWXCardBrandMastercard;
extern AWXCardBrand const AWXCardBrandDiscover;
extern AWXCardBrand const AWXCardBrandJCB;
extern AWXCardBrand const AWXCardBrandDinersClub;
extern AWXCardBrand const AWXCardBrandUnionPay;
extern AWXCardBrand const AWXCardBrandMaestro;

FOUNDATION_EXPORT NSErrorDomain const AWXSDKErrorDomain;

typedef NS_ENUM(NSInteger, AWXSDKErrorCode) {
    AWXSDKErrorCodeInternalError = -1,
    AWXSDKErrorCodeUserCancelled = NSUserCancelledError
};

NS_ASSUME_NONNULL_END
