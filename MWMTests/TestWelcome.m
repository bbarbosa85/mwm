//
//  TestWelcome.m
//
//  The first-launch tour: four steps, the last one opens Settings, Skip tour closes it, and it is only pending on a first
//  launch that was not shown before.
//

#import <XCTest/XCTest.h>
#import "MWMWelcomeWindow.h"
#import "MWMDisplays.h"
#import "MWMProfiles.h"
#import "MWMConfigDocument.h"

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

- (void)testItHasFiveStepsStartingWithWelcomeAndEndingOnProfiles {
  MWMWelcomeView *view = [MWMWelcomeView welcomeView];
  for (NSInteger i = 0; i < 5; i++) {
    NSString *identifier = [NSString stringWithFormat:@"welcome-step-%ld", (long)i];
    XCTAssertNotNil([self viewIn:view identifier:identifier]);
  }
  XCTAssertNil([self viewIn:view identifier:@"welcome-step-5"]);
  XCTAssertNotNil([(NSImageView *)[self viewIn:view identifier:@"welcome-logo"] image], @"the MWM logo is on the first screen");
  NSButton *next = (NSButton *)[self viewIn:view identifier:@"welcome-next"];
  XCTAssertEqualObjects([next title], @"Next");
  XCTAssertTrue([(NSButton *)[self viewIn:view identifier:@"welcome-back"] isHidden], @"nothing to go back to");
  XCTAssertEqualObjects([(NSButton *)[self viewIn:view identifier:@"welcome-step-0"] accessibilityLabel], @"Welcome");
  view.step = 4;
  XCTAssertEqualObjects([next title], @"Open Settings");
  XCTAssertTrue([(NSButton *)[self viewIn:view identifier:@"welcome-skip"] isHidden]);
  NSButton *last = (NSButton *)[self viewIn:view identifier:@"welcome-step-4"];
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
  [(NSButton *)[self viewIn:view identifier:@"welcome-step-4"] performClick:nil];
  XCTAssertEqual(view.step, 4, @"a step on the left can be picked directly");
}

- (void)testTheLastStepOpensSettingsAndSkipJustCloses {
  MWMWelcomeView *view = [MWMWelcomeView welcomeView];
  __block NSNumber *result = nil;
  view.onFinish = ^(BOOL openSettings) { result = @(openSettings); };
  [(NSButton *)[self viewIn:view identifier:@"welcome-skip"] performClick:nil];
  XCTAssertEqualObjects(result, @NO);
  view.step = 4;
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

- (void)testDetectScreensIsOnTheScreensStepOnly {
  MWMWelcomeView *view = [MWMWelcomeView welcomeView];
  NSButton *detect = (NSButton *)[self viewIn:view identifier:@"welcome-detect"];
  XCTAssertTrue([detect isHidden]);
  view.step = 1;
  XCTAssertFalse([detect isHidden]);
  [MWMDisplays setConnectedOverride:@[[MWMDisplay displayNamed:@"A" width:1920 height:1080 builtIn:NO x:0 y:0],
                                      [MWMDisplay displayNamed:@"B" width:1920 height:1080 builtIn:NO x:1920 y:0]]];
  [detect performClick:nil];
  XCTAssertEqual(view.step, 1);
}

- (void)testTheLastStepNamesTheProfileAndABadNameStaysPut {
  MWMWelcomeView *view = [MWMWelcomeView welcomeView];
  XCTAssertEqualObjects(view.profileName, @"default");
  NSTextField *field = (NSTextField *)[self viewIn:view identifier:@"welcome-profile-name"];
  XCTAssertNotNil(field);
  [field setStringValue:@"  Desk  "];
  XCTAssertEqualObjects(view.profileName, @"Desk");
  view.step = 4;
  __block BOOL finished = NO;
  view.onFinish = ^(BOOL open) { finished = YES; };
  [field setStringValue:@"a/b"];
  [(NSButton *)[self viewIn:view identifier:@"welcome-next"] performClick:nil];
  XCTAssertFalse(finished, @"a name that can't be a file name is explained, not accepted");
  [field setStringValue:@"Desk"];
  [(NSButton *)[self viewIn:view identifier:@"welcome-next"] performClick:nil];
  XCTAssertTrue(finished);
}

- (void)testTheFirstProfileHasTheDefaultsAndNamedScreensAndIsActive {
  NSString *home = [NSTemporaryDirectory() stringByAppendingPathComponent:[[NSUUID UUID] UUIDString]];
  [[NSFileManager defaultManager] createDirectoryAtPath:home withIntermediateDirectories:YES attributes:nil error:nil];
  [MWMProfiles setHomeDirectory:home];
  [self addTeardownBlock:^{
    [MWMProfiles setHomeDirectory:nil];
    [[NSFileManager defaultManager] removeItemAtPath:home error:nil];
  }];
  [MWMDisplays setConnectedOverride:@[[MWMDisplay displayNamed:@"Built-in" width:1512 height:982 builtIn:YES x:0 y:0]]];
  NSError *error = nil;
  NSString *name = [MWMWelcomeWindow createFirstProfileNamed:@"Desk" error:&error];
  XCTAssertEqualObjects(name, @"Desk", @"%@", error);
  XCTAssertEqualObjects([MWMProfiles activeName], @"Desk");
  NSString *text = [NSString stringWithContentsOfFile:[MWMProfiles pathForName:@"Desk"] encoding:NSUTF8StringEncoding error:nil];
  XCTAssertTrue([text length] > 0);
  MWMConfigDocument *doc = [MWMConfigDocument documentFromString:text lenient:YES error:nil];
  XCTAssertTrue([doc.monitors count] >= 1, @"the connected screen is named");
  XCTAssertTrue([doc.bindings count] > 0, @"the shortcuts to start with");
  NSString *again = [MWMWelcomeWindow createFirstProfileNamed:@"Desk" error:nil];
  XCTAssertNotEqualObjects(again, @"Desk", @"a taken name gets another");
}

@end
