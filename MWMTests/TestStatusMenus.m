//
//  TestStatusMenus.m
//
//  The menu bar menu: Keyboard, Snapshots, Profiles, Backup and the pages of the window.
//
//  This program is free software: you can redistribute it and/or modify
//  it under the terms of the GNU General Public License as published by
//  the Free Software Foundation, either version 3 of the License, or
//  (at your option) any later version.
//
//  This program is distributed in the hope that it will be useful,
//  but WITHOUT ANY WARRANTY; without even the implied warranty of
//  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
//  GNU General Public License for more details.
//
//  You should have received a copy of the GNU General Public License
//  along with this program.  If not, see http://www.gnu.org/licenses

#import <XCTest/XCTest.h>
#import "MWMStatusMenus.h"
#import "MWMAlert.h"
#import "MWMProfiles.h"
#import "MWMSnapshots.h"
#import "Snapshot.h"
#import "SnapshotList.h"
#import "WindowSnapshot.h"

@interface TestStatusMenus : XCTestCase
@property (strong) NSMutableDictionary *lists;
@end

@implementation TestStatusMenus

- (SnapshotList *)listNamed:(NSString *)name keep:(BOOL)keep {
  Snapshot *snapshot = [[Snapshot alloc] init];
  [snapshot addWindow:[[WindowSnapshot alloc] initWithAppName:@"Safari" title:@"x" topLeft:NSMakePoint(0, 0) size:NSMakeSize(100, 100)] app:@"Safari"];
  SnapshotList *list = [[SnapshotList alloc] initWithName:name saveToDisk:keep isStack:NO];
  [list addSnapshot:snapshot];
  return list;
}

- (void)setUp {
  self.lists = [NSMutableDictionary dictionary];
  self.lists[@"work"] = [self listNamed:@"work" keep:YES];
  self.lists[@"couch"] = [self listNamed:@"couch" keep:NO];
  [MWMSnapshots setListsOverride:self.lists];
}

- (void)tearDown { [MWMSnapshots setListsOverride:nil]; }

- (NSArray<NSString *> *)titles:(NSMenu *)menu {
  NSMutableArray *titles = [NSMutableArray array];
  for (NSMenuItem *item in [menu itemArray]) [titles addObject:[item isSeparatorItem] ? @"-" : [item title]];
  return titles;
}

- (void)testTheSnapshotsMenuListsEachSnapshotWithItsOwnSubmenu {
  NSMenu *menu = [[MWMStatusMenus shared] snapshotsMenu];
  [[MWMStatusMenus shared] menuNeedsUpdate:menu];
  XCTAssertEqualObjects([self titles:menu], (@[@"Save Current Windows…", @"-", @"couch", @"work", @"-", @"Manage Snapshots…"]));
  NSMenu *work = [[menu itemWithTitle:@"work"] submenu];
  XCTAssertEqualObjects([self titles:work], (@[@"Restore", @"Update with Current Windows", @"-", @"Keep after Restart", @"-", @"Delete…"]));
  XCTAssertEqual([[work itemWithTitle:@"Keep after Restart"] state], NSControlStateValueOn);
  XCTAssertEqual([[[[menu itemWithTitle:@"couch"] submenu] itemWithTitle:@"Keep after Restart"] state], NSControlStateValueOff);
  XCTAssertEqualObjects([[work itemWithTitle:@"Restore"] representedObject], @"work");
}

- (void)testTheSnapshotsMenuRefreshesWhenItOpens {
  NSMenu *menu = [[MWMStatusMenus shared] snapshotsMenu];
  [[MWMStatusMenus shared] menuNeedsUpdate:menu];
  self.lists[@"focus"] = [self listNamed:@"focus" keep:YES];
  [[MWMStatusMenus shared] menuNeedsUpdate:menu];
  XCTAssertTrue([[self titles:menu] containsObject:@"focus"]);
  [self.lists removeAllObjects];
  [[MWMStatusMenus shared] menuNeedsUpdate:menu];
  XCTAssertTrue([[self titles:menu] containsObject:@"No snapshots yet"]);
  XCTAssertFalse([[menu itemWithTitle:@"No snapshots yet"] isEnabled]);
}

- (void)testChoosingKeepAfterRestartFlipsIt {
  NSMenu *menu = [[MWMStatusMenus shared] menuForSnapshotNamed:@"couch" keep:NO];
  NSMenuItem *keep = [menu itemWithTitle:@"Keep after Restart"];
  [NSApp sendAction:[keep action] to:[keep target] from:keep];
  XCTAssertTrue([self.lists[@"couch"] saveToDisk]);
}

- (void)testThePagesMenuHasEveryPageOfTheWindow {
  NSMenu *menu = [[MWMStatusMenus shared] pagesMenu];
  XCTAssertEqualObjects([self titles:menu], (@[@"Modifiers", @"Bindings", @"-", @"Displays", @"Slots", @"-", @"General", @"Advanced", @"Other Aliases", @"-", @"Snapshots", @"Profiles", @"Backup"]));
  XCTAssertEqualObjects([self titles:[[MWMStatusMenus shared] keyboardMenu]], (@[@"Modifiers", @"-", @"Bindings Map", @"Bindings List", @"-", @"New Shortcut…"]));
}

#pragma mark - Switching profiles from the menu

static NSString *const kGood = @"version: 2\nbindings:\n  - key: r\n    action: relaunch\n";

// A temporary home with two profiles, "default" running; the menu's alerts and restart replaced.
- (NSString *)homeWithProfiles:(NSDictionary<NSString *, NSString *> *)profiles {
  NSString *home = [NSTemporaryDirectory() stringByAppendingPathComponent:[[NSUUID UUID] UUIDString]];
  [[NSFileManager defaultManager] createDirectoryAtPath:home withIntermediateDirectories:YES attributes:nil error:nil];
  [MWMProfiles setHomeDirectory:home];
  [MWMProfiles createNamed:@"default" text:kGood error:nil];
  for (NSString *name in profiles) [MWMProfiles createNamed:name text:profiles[name] error:nil];
  [self addTeardownBlock:^{
    [MWMProfiles setHomeDirectory:nil];
    [[NSFileManager defaultManager] removeItemAtPath:home error:nil];
    [MWMStatusMenus shared].alertRunner = nil;
    [MWMStatusMenus shared].relaunchHandler = nil;
  }];
  return home;
}

- (NSMenuItem *)itemForProfile:(NSString *)name {
  NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:name action:nil keyEquivalent:@""];
  [item setRepresentedObject:name];
  return item;
}

- (void)testChoosingAProfileAsksThenMakesItRunningAndRestarts {
  [self homeWithProfiles:@{@"desk": kGood}];
  MWMStatusMenus *menus = [MWMStatusMenus shared];
  __block NSString *asked = nil;
  __block NSArray *buttons = nil;
  __block NSUInteger relaunches = 0;
  menus.alertRunner = ^NSModalResponse(MWMAlert *alert) { asked = alert.messageText; buttons = [[alert valueForKey:@"buttons"] valueForKey:@"title"]; return NSAlertFirstButtonReturn; };
  menus.relaunchHandler = ^{ relaunches++; };
  [menus profileChosen:[self itemForProfile:@"desk"]];
  XCTAssertEqualObjects(asked, @"Switch to “desk”?");
  XCTAssertEqualObjects(buttons, (@[@"Switch and Restart", @"Cancel"]));
  XCTAssertEqualObjects([MWMProfiles activeName], @"desk", @"applied right away");
  XCTAssertEqual(relaunches, 1u, @"and MWM restarts");
}

- (void)testCancellingTheQuestionChangesNothing {
  [self homeWithProfiles:@{@"desk": kGood}];
  MWMStatusMenus *menus = [MWMStatusMenus shared];
  __block NSUInteger relaunches = 0;
  menus.alertRunner = ^NSModalResponse(MWMAlert *alert) { return NSAlertSecondButtonReturn; };
  menus.relaunchHandler = ^{ relaunches++; };
  [menus profileChosen:[self itemForProfile:@"desk"]];
  XCTAssertEqualObjects([MWMProfiles activeName], @"default");
  XCTAssertEqual(relaunches, 0u);
}

- (void)testChoosingTheRunningProfileDoesNotAsk {
  [self homeWithProfiles:@{@"desk": kGood}];
  MWMStatusMenus *menus = [MWMStatusMenus shared];
  __block BOOL asked = NO;
  menus.alertRunner = ^NSModalResponse(MWMAlert *alert) { asked = YES; return NSAlertSecondButtonReturn; };
  [menus profileChosen:[self itemForProfile:@"default"]];
  XCTAssertFalse(asked);
}

- (void)testAProfileWithErrorsIsNotSwitchedToAndTheAlertSaysWhy {
  [self homeWithProfiles:@{@"broken": @"version: 2\nbindings:\n  - key: r\n    action: ${missing}\n"}];
  MWMStatusMenus *menus = [MWMStatusMenus shared];
  __block NSString *title = nil, *detail = nil;
  __block NSUInteger relaunches = 0;
  menus.alertRunner = ^NSModalResponse(MWMAlert *alert) { title = alert.messageText; detail = alert.informativeText; return NSAlertSecondButtonReturn; };
  menus.relaunchHandler = ^{ relaunches++; };
  XCTAssertFalse([menus switchToProfileNamed:@"broken"]);
  XCTAssertEqualObjects(title, @"“broken” can't be used yet");
  XCTAssertTrue([detail containsString:@"MWM keeps running “default”"], @"%@", detail);
  XCTAssertEqualObjects([MWMProfiles activeName], @"default");
  XCTAssertEqual(relaunches, 0u);
}

- (void)testTheProfilesMenuChecksTheActiveOne {
  NSMenu *menu = [[NSMenu alloc] initWithTitle:@"Profiles"];
  [[MWMStatusMenus shared] showProfiles:@[@"default", @"desk"] active:@"desk" inMenu:menu];
  XCTAssertEqualObjects([self titles:menu], (@[@"default", @"desk", @"-", @"Manage Profiles…"]));
  XCTAssertEqual([[menu itemAtIndex:0] state], NSControlStateValueOff);
  XCTAssertEqual([[menu itemAtIndex:1] state], NSControlStateValueOn);
  [[MWMStatusMenus shared] showProfiles:@[] active:@"default" inMenu:menu];
  XCTAssertEqualObjects([self titles:menu], (@[@"No profiles yet", @"-", @"Manage Profiles…"]));
  XCTAssertFalse([[menu itemAtIndex:0] isEnabled]);
}

- (void)testTheBackupMenuSyncsAndOpensTheSettings {
  MWMStatusMenus *menus = [MWMStatusMenus shared];
  NSMenu *menu = [[NSMenu alloc] initWithTitle:@"Backup"];
  [menus showBackupInMenu:menu lastSync:@"Last synced today, 10:42"];
  XCTAssertEqualObjects([self titles:menu], (@[@"Sync Now", @"Last synced today, 10:42", @"-", @"Backup Settings…"]));
  XCTAssertTrue([[menu itemAtIndex:0] isEnabled]);
  XCTAssertFalse([[menu itemAtIndex:1] isEnabled], @"it's only information");
  [menus showBackupInMenu:menu lastSync:nil];
  XCTAssertEqualObjects([self titles:menu], (@[@"Sync Now", @"Not synced yet", @"-", @"Backup Settings…"]));
}

- (void)testTheStatusMenuFollowsTheSidebarOrder {
  SEL build = NSSelectorFromString(@"buildStatusMenu");
  id delegate = [NSApp delegate];
  XCTAssertTrue([delegate respondsToSelector:build]);
  NSMenu *menu = [delegate performSelector:build];
  NSArray *titles = [self titles:menu];
  NSUInteger keyboard = [titles indexOfObject:@"Keyboard"], snapshots = [titles indexOfObject:@"Snapshots"], profiles = [titles indexOfObject:@"Profiles"], backup = [titles indexOfObject:@"Backup"];
  NSUInteger reload = [titles indexOfObject:@"Reload Configuration"], login = [titles indexOfObject:@"Launch MWM at Login"], configure = [titles indexOfObject:@"Settings…"];
  NSUInteger about = [titles indexOfObject:@"About MWM"], updates = [titles indexOfObject:@"Check for Updates…"];
  XCTAssertEqual(keyboard, 0u, @"%@", titles);
  XCTAssertTrue(keyboard < snapshots && snapshots < profiles && profiles < backup, @"the shared pages in the sidebar's order: %@", titles);
  XCTAssertTrue(backup < reload && reload < login && login < configure && configure < about, @"%@", titles);
  XCTAssertEqual(login, reload + 1, @"Reload Configuration, then Launch at Login");
  XCTAssertEqualObjects([titles objectAtIndex:snapshots - 1], @"-");
  XCTAssertEqualObjects([titles objectAtIndex:reload - 1], @"-");
  XCTAssertEqualObjects([titles objectAtIndex:configure - 1], @"-");
  XCTAssertNotNil([[menu itemWithTitle:@"Keyboard"] submenu]);
  XCTAssertNotNil([[menu itemWithTitle:@"Snapshots"] submenu]);
  XCTAssertNotNil([[menu itemWithTitle:@"Profiles"] submenu]);
  XCTAssertNotNil([[menu itemWithTitle:@"Backup"] submenu]);
  XCTAssertEqual([titles indexOfObject:@"Backup…"], (NSUInteger)NSNotFound);
  XCTAssertEqual([titles indexOfObject:@"Open Page"], (NSUInteger)NSNotFound);
  XCTAssertEqual(updates, about + 1, @"grouped right under About: %@", titles);
  XCTAssertEqualObjects([titles objectAtIndex:[titles count] - 3], @"Check for Updates…");
  XCTAssertEqualObjects([titles objectAtIndex:[titles count] - 2], @"-");
  XCTAssertEqualObjects([titles lastObject], @"Quit MWM");
}

@end
