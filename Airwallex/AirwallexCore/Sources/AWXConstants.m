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
#import "AWXDefaultActionProvider.h"
#import "AWXPaymentIntentResponse.h"
#import "AWXPaymentMethod.h"

NSErrorDomain const AWXSDKErrorDomain = @"com.airwallex.error";

NSString *const AWXThreatMatrixOrganizationID = @"w2txo5aa";
NSString *const AWXThreatMatrixFingerprintServer = @"imgs.signifyd.com";

NSString *const AWXCardKey = @"card";
NSString *const AWXThreeDSReturnURL = @"https://www.airwallex.com";
NSString *const AWXThreeDSCheckEnrollment = @"3dsCheckEnrollment";
NSString *const AWXThreeDSWatingDeviceDataCollection = @"WAITING_DEVICE_DATA_COLLECTION";
NSString *const AWXThreeDSWaitingUserInfoInput = @"WAITING_USER_INFO_INPUT";

NSString *const AWXThreeDSValidate = @"3dsValidate";
NSString *const AWXThreeDSContinue = @"3ds_continue";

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

NSString *FormatAirwallexSDKMode(AirwallexSDKMode mode) {
    switch (mode) {
    case AirwallexSDKDemoMode:
        return @"demo";
    case AirwallexSDKStagingMode:
        return @"staging";
    case AirwallexSDKProductionMode:
        return @"production";
    case AirwallexSDKPreviewMode:
        return @"preview";
    }
}

NSString *FormatNextTriggerByType(AirwallexNextTriggerByType type) {
    switch (type) {
    case AirwallexNextTriggerByCustomerType:
        return @"customer";
    case AirwallexNextTriggerByMerchantType:
        return @"merchant";
    }
}

AWXTextFieldType GetTextFieldTypeByUIType(NSString *uiType) {
    if ([uiType isEqualToString:@"email"]) {
        return AWXTextFieldTypeEmail;
    } else if ([uiType isEqualToString:@"phone"]) {
        return AWXTextFieldTypePhoneNumber;
    }
    return AWXTextFieldTypeDefault;
}

NSString *_Nullable FormatMerchantTriggerReason(AirwallexMerchantTriggerReason reason) {
    switch (reason) {
    case AirwallexMerchantTriggerReasonUndefined:
        return nil;
    case AirwallexMerchantTriggerReasonUnscheduled:
        return @"unscheduled";
    case AirwallexMerchantTriggerReasonScheduled:
        return @"scheduled";
    case AirwallexMerchantTriggerReasonInstallments:
        return @"installments";
    }
}

_Nullable Class ClassToHandleFlowForPaymentMethodType(AWXPaymentMethodType *type) {
    if ([type.name isEqualToString:AWXCardKey]) {
        return NSClassFromString(@"AWXCardProvider");
    } else if ([type.name isEqualToString:AWXApplePayKey]) {
        return NSClassFromString(@"AWXApplePayProvider");
    } else if (type.hasSchema) {
        return NSClassFromString(@"AWXDefaultProvider");
    } else {
        return Nil;
    }
}

Class ClassToHandleNextActionForType(AWXConfirmPaymentNextAction *nextAction) {
    Class providerClass = nil;
    if ([nextAction.type isEqualToString:@"call_sdk"]) {
        providerClass = NSClassFromString(@"AWXWeChatPayActionProvider");
    } else if ([nextAction.type isEqualToString:@"redirect_iframe"] || [nextAction.type isEqualToString:@"redirect_form"]) {
        // Card 3DS. `redirect_iframe` is the effortless flow (API 2024-06-14+):
        // a single hosted proxy page (url contains `domain_secure`) that drives
        // device-data-collection + challenge and finalises confirm_continue
        // server-side. `redirect_form` is kept for the legacy staged flow.
        providerClass = NSClassFromString(@"AWX3DSActionProvider");
    } else if ([nextAction.type isEqualToString:@"redirect"]) {
        providerClass = NSClassFromString(@"AWXRedirectActionProvider");
    }
    return providerClass ?: AWXDefaultActionProvider.class;
}
