//
//  AWXConstantsTest.m
//  CoreTests
//
//  Created by Jin Wang on 22/3/2022.
//  Copyright © 2022 Airwallex. All rights reserved.
//

#import "AWXConstants.h"
#import <XCTest/XCTest.h>

#pragma mark - Sample providers for test purposes

@interface AWXConstantsTest : XCTestCase

@end

@implementation AWXConstantsTest

- (void)testErrorDomain {
    XCTAssertEqualObjects(AWXSDKErrorDomain, @"com.airwallex.error");
}

@end
