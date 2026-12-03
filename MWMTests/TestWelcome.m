//
//  TestWelcome.m
//
//  The first-launch tour: four steps, the last one opens Settings, Skip tour closes it, and it is only pending on a first
//  launch that was not shown before.
//

#import <XCTest/XCTest.h>
#import "MWMWelcomeWindow.h"
#import "MWMDisplays.h"

@interface TestWelcome : XCTestCase
@end

@implementation TestWelcome

- (void)setUp {
  [MWMWelcomeWindow resetForTests];
  [MWMDisplays setConnectedOverride:@[[MWMDisplay displayNamed:@"Built-in" width:1512 height:982 builtIn:YES x:0 y:0]]];
}

- (void)tearDown {
  [MWMWelcomeWindow resetForTests];
  [MWMDisplays setConnectedOverride:nil];
}

- (NSView *)viewIn:(NSView *)root identifier:(NSString *)identifier {
  if ([[root identifier] isEqualToString:identifier]) return root;
  for (NSView *sub in [root subviews]) {
    NSView *found = [self viewIn:sub identifier:identifier];
    if (found != nil) return found;
  }
  return nil;
}

- (void)testItHasFourStepsAndTheLastIsProfiles {
  MWMWelcomeView *view = [MWMWelcomeView welcomeView];
  for (NSInteger i = 0; i < 4; i++) {
    NSString *identifier = [NSString stringWithFormat:@"welcome-step-%ld", (long)i];
    XCTAssertNotNil([self viewIn:view identifier:identifier]);
  }
  XCTAssertNil([self viewIn:view identifier:@"welcome-step-4"]);
  XCTAssertNotNil([(NSImageView *)[self viewIn:view identifier:@"welcome-logo"] image], @"the MWM logo is on the first screen");
  NSButton *next = (NSButton *)[self viewIn:view identifier:@"welcome-next"];
  XCTAssertEqualObjects([next title], @"Next");
  XCTAssertTrue([(NSButton *)[self viewIn:view identifier:@"welcome-back"] isHidden], @"nothing to go back to");
  view.step = 3;
  XCTAssertEqualObjects([next title], @"Open Settings");
  XCTAssertTrue([(NSButton *)[self viewIn:view identifier:@"welcome-skip"] isHidden]);
  NSButton *last = (NSButton *)[self viewIn:view identifier:@"welcome-step-3"];
  XCTAssertEqualObjects([last accessibilityLabel], @"Profiles");
}

- (void)testNextAndBackWalkTheSteps {
  MWMWelcomeView *view = [MWMWelcomeView welcomeView];
  NSButton *next = (NSButton *)[self viewIn:view identifier:@"welcome-next"];
  NSButton *back = (NSButton *)[self viewIn:view identifier:@"welcome-back"];
  [next performClick:nil];
  [next performClick:nil];
  XCTAssertEqual(view.step, 2);
  [back performClick:nil];
  XCTAssertEqual(view.step, 1);
  [(NSButton *)[self viewIn:view identifier:@"welcome-step-3"] performClick:nil];
  XCTAssertEqual(view.step, 3, @"a step on the left can be picked directly");
}

- (void)testTheLastStepOpensSettingsAndSkipJustCloses {
  MWMWelcomeView *view = [MWMWelcomeView welcomeView];
  __block NSNumber *result = nil;
  view.onFinish = ^(BOOL openSettings) { result = @(openSettings); };
  [(NSButton *)[self viewIn:view identifier:@"welcome-skip"] performClick:nil];
  XCTAssertEqualObjects(result, @NO);
  view.step = 3;
  [(NSButton *)[self viewIn:view identifier:@"welcome-next"] performClick:nil];
  XCTAssertEqualObjects(result, @YES);
}

- (void)testItIsPendingOnlyOnAFirstLaunchNotShownBefore {
  XCTAssertFalse([MWMWelcomeWindow isPending]);
  [MWMWelcomeWindow noteLaunchWithNoConfiguration];
  XCTAssertTrue([MWMWelcomeWindow isPending]);
  [MWMWelcomeWindow resetForTests];
  [[NSUserDefaults standardUserDefaults] setBool:YES forKey:@"MWMWelcomeShown"];
  [MWMWelcomeWindow noteLaunchWithNoConfiguration];
  XCTAssertFalse([MWMWelcomeWindow isPending], @"it was shown once already");
}

@end
