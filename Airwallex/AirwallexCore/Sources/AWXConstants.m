//
//  AWXConstants.m
//  Airwallex
//
//  Created by Victor Zhu on 2020/2/25.
//  Copyright © 2020 Airwallex. All rights reserved.
//

#import "AWXConstants.h"
#import "AWXAPIClient.h"
#import "AWXCardValidator.h"
#import "AWXPaymentIntentResponse.h"
#import "AWXPaymentMethod.h"

NSErrorDomain const AWXSDKErrorDomain = @"com.airwallex.error";

NSString *const AWXCardKey = @"card";
NSString *const AWXThreeDSReturnURL = @"https://www.airwallex.com";

NSString *const AWXWeChatPayKey = @"wechatpay";
NSString *const AWXApplePayKey = @"applepay";

AWXCardBrand const AWXCardBrandVisa = @"visa";
AWXCardBrand const AWXCardBrandAmex = @"amex";
AWXCardBrand const AWXCardBrandMastercard = @"mastercard";
AWXCardBrand const AWXCardBrandDiscover = @"discover";
AWXCardBrand const AWXCardBrandJCB = @"jcb";
AWXCardBrand const AWXCardBrandDinersClub = @"diners";
AWXCardBrand const AWXCardBrandUnionPay = @"unionpay";
AWXCardBrand const AWXCardBrandMaestro = @"maestro";

// API version 2024-02-22+ renamed the payment flow values: inapp -> mobile_app,
// mweb -> mobile_web, webqr -> qrcode.
AWXPaymentMethodFlow const AWXPaymentMethodFlowApp = @"mobile_app";
AWXPaymentMethodFlow const AWXPaymentMethodFlowWeb = @"mobile_web";
AWXPaymentMethodFlow const AWXPaymentMethodFlowQrcode = @"qrcode";

NSString *const AWXPaymentTransactionModeOneOff = @"oneoff";
NSString *const AWXPaymentTransactionModeRecurring = @"recurring";

NSArray<PKPaymentNetwork> *AWXApplePaySupportedNetworks(void) {
    NSArray<PKPaymentNetwork> *shared = @[
        PKPaymentNetworkVisa,
        PKPaymentNetworkMasterCard,
        PKPaymentNetworkChinaUnionPay,
        PKPaymentNetworkAmex,
        PKPaymentNetworkDiscover,
        PKPaymentNetworkJCB,
        PKPaymentNetworkMaestro
    ];
    return shared;
}
