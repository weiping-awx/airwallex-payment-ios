//
//  AWXAPIClientTest.m
//  AirwallexTests
//
//  Created by Victor Zhu on 2020/3/30.
//  Copyright © 2020 Airwallex. All rights reserved.
//

#import "AWXAPIClient.h"
#import <XCTest/XCTest.h>

@interface AWXAPIClientTest : XCTestCase

@end

@implementation AWXAPIClientTest

- (void)testDisableAnalytics {
    [Airwallex disableAnalytics];
    XCTAssertFalse([Airwallex analyticsEnabled]);
}

- (void)testEnableAnalytics {
    [Airwallex enableAnalytics];
    XCTAssertTrue([Airwallex analyticsEnabled]);
}

- (void)testEnableLocalLogFile {
    [Airwallex enableLocalLogFile];
    XCTAssertTrue([Airwallex isLocalLogFileEnabled]);
}

- (void)testDisableLocalLogFile {
    [Airwallex disableLocalLogFile];
    XCTAssertFalse([Airwallex isLocalLogFileEnabled]);
}

@end
