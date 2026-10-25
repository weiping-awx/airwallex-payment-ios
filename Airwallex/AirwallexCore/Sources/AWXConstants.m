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

AWXCardBrand const AWXCardBrandVisa = @"visa";
AWXCardBrand const AWXCardBrandAmex = @"amex";
AWXCardBrand const AWXCardBrandMastercard = @"mastercard";
AWXCardBrand const AWXCardBrandDiscover = @"discover";
AWXCardBrand const AWXCardBrandJCB = @"jcb";
AWXCardBrand const AWXCardBrandDinersClub = @"diners";
AWXCardBrand const AWXCardBrandUnionPay = @"unionpay";
AWXCardBrand const AWXCardBrandMaestro = @"maestro";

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
