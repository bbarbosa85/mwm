//
//  TestMWMDisplays.m
//  Slate
//
//  Tests for screen roles: matching displays, numbering identical ones, and
//  turning a role into a screen reference when the config loads.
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
#import "MWMDisplays.h"
#import "MWMConfigDocument.h"
#import "ConfigurationDisplaysView.h"
#import "MWMAlert.h"

@interface TestMWMDisplays : XCTestCase
@property (strong) NSArray<MWMDisplay *> *dock;   // built-in + two identical external screens
@end

@implementation TestMWMDisplays

- (void)setUp {
  // Listed out of order on purpose: roles go by position, not by list order.
  MWMDisplay *right = [MWMDisplay displayNamed:@"Samsung S27" width:2560 height:1440 builtIn:NO x:1800 + 2560 y:0];
  MWMDisplay *builtIn = [MWMDisplay displayNamed:@"Built-in Retina Display" width:1800 height:1169 builtIn:YES x:0 y:0];
  MWMDisplay *left = [MWMDisplay displayNamed:@"Samsung S27" width:2560 height:1440 builtIn:NO x:1800 y:0];
  self.dock = @[right, builtIn, left];
  [MWMDisplays setConnectedOverride:self.dock];
}

- (void)tearDown {
  [MWMDisplays setConnectedOverride:nil];
}

- (void)testBuiltInRole {
  MWMDisplay *found = [MWMDisplays displayForRole:@"display: built-in" in:self.dock];
  XCTAssertTrue(found.builtIn);
  XCTAssertEqualObjects([MWMDisplays roleForDisplay:found in:self.dock], @"display: built-in");
}

- (void)testIdenticalScreensAreNumberedLeftToRight {
  MWMDisplay *first = [MWMDisplays displayForRole:@"display: Samsung S27 2560x1440 #1" in:self.dock];
  MWMDisplay *second = [MWMDisplays displayForRole:@"display: Samsung S27 2560x1440 #2" in:self.dock];
  XCTAssertEqual(first.originX, 1800);
  XCTAssertEqual(second.originX, 1800 + 2560);
  XCTAssertEqualObjects([MWMDisplays roleForDisplay:second in:self.dock], @"display: Samsung S27 2560x1440 #2");
  XCTAssertNil([MWMDisplays displayForRole:@"display: Samsung S27 2560x1440 #3" in:self.dock]);
}

- (void)testAUniqueScreenNeedsNoNumber {
  NSArray *undocked = @[self.dock[1], self.dock[2]];
  MWMDisplay *only = undocked[1];
  XCTAssertEqualObjects([MWMDisplays roleForDisplay:only in:undocked], @"display: Samsung S27 2560x1440");
  XCTAssertEqual([MWMDisplays displayForRole:@"display: Samsung S27" in:undocked], only, @"size is optional");
  XCTAssertEqual([MWMDisplays displayForRole:@"display: Samsung S27 #1" in:undocked], only);
  XCTAssertNil([MWMDisplays displayForRole:@"display: Samsung S27 3840x2160" in:undocked], @"another size is another screen");
}

- (void)testRolesBecomeReferencesAndMissingScreensFallBack {
  XCTAssertEqualObjects([MWMDisplays referenceForValue:@"display: built-in" displays:self.dock], @"ordered:0");
  XCTAssertEqualObjects([MWMDisplays referenceForValue:@"display: Samsung S27 2560x1440 #2" displays:self.dock], @"ordered:2");
  XCTAssertEqualObjects([MWMDisplays referenceForValue:@"display: Dell U2723QE" displays:self.dock], @"ordered:99", @"not connected: no such screen, so the current one is used");
  XCTAssertEqualObjects([MWMDisplays referenceForValue:@"0" displays:self.dock], @"0", @"old numeric references are left alone");
  XCTAssertEqualObjects([MWMDisplays referenceForValue:@"5120x1440" displays:self.dock], @"5120x1440");
}

- (void)testNamesAreSuggestedFromTheModel {
  XCTAssertEqualObjects([MWMDisplays suggestedNameForDisplay:self.dock[1] in:self.dock], @"monitor-built-in");
  XCTAssertEqualObjects([MWMDisplays suggestedNameForDisplay:self.dock[2] in:self.dock], @"monitor-samsung-s27-1");
  XCTAssertEqualObjects([MWMDisplays suggestedNameForDisplay:self.dock[0] in:self.dock], @"monitor-samsung-s27-2");
  NSArray *undocked = @[self.dock[1], self.dock[2]];
  XCTAssertEqualObjects([MWMDisplays suggestedNameForDisplay:self.dock[2] in:undocked], @"monitor-samsung-s27");
}

- (void)testOldNumbersPointAtDisplays {
  XCTAssertTrue([MWMDisplays displayForNumber:0 leftToRight:YES in:self.dock].builtIn);
  XCTAssertEqual([MWMDisplays displayForNumber:2 leftToRight:YES in:self.dock].originX, 1800 + 2560);
  XCTAssertEqual([MWMDisplays displayForNumber:0 leftToRight:NO in:self.dock].originX, 1800 + 2560, @"listed order when not sorting");
  XCTAssertNil([MWMDisplays displayForNumber:3 leftToRight:YES in:self.dock]);
}

- (void)testTheConfigLoadsRolesAsReferences {
  MWMConfigDocument *doc = [MWMConfigDocument documentFromString:
      @"monitors:\n  desk-right: \"display: Samsung S27 2560x1440 #2\"\n  gone: \"display: Dell U2723QE\"\n  old: \"1\"\n"
       "positions:\n  half: move 0;0 1;1\n"
       "bindings:\n  - key: a\n    mods: ctrl\n    action: ${half} ${desk-right}\n"
       "  - key: b\n    mods: ctrl\n    action: throw ${gone}\n"
       "  - key: c\n    mods: ctrl\n    action: throw ${old}\n" error:nil];
  NSError *error = nil;
  MWMResolvedConfig *resolved = [doc resolve:&error];
  XCTAssertNotNil(resolved, @"%@", error);
  XCTAssertEqualObjects(resolved.bindings[0].action, @"move 0;0 1;1 ordered:2");
  XCTAssertEqualObjects(resolved.bindings[1].action, @"throw ordered:99");
  XCTAssertEqualObjects(resolved.bindings[2].action, @"throw 1");
}

#pragma mark - Displays page

- (NSArray *)subviewsOf:(NSView *)view ofClass:(Class)cls {
  NSMutableArray *found = [NSMutableArray array];
  if ([view isKindOfClass:cls]) [found addObject:view];
  for (NSView *child in [view subviews]) [found addObjectsFromArray:[self subviewsOf:child ofClass:cls]];
  return found;
}

- (ConfigurationDisplaysView *)pageForDocument:(MWMConfigDocument *)doc {
  ConfigurationDisplaysView *page = [[ConfigurationDisplaysView alloc] initWithFrame:NSMakeRect(0, 0, 900, 600)];
  page.document = doc;
  return page;
}

- (NSButton *)buttonTitled:(NSString *)title in:(NSView *)root {
  for (NSButton *button in [self subviewsOf:root ofClass:[NSButton class]]) if ([[button title] isEqualToString:title]) return button;
  return nil;
}

- (void)testDetectingAddsEveryScreenOnce {
  MWMConfigDocument *doc = [MWMConfigDocument documentFromString:@"monitors:\n  existing: \"0\"\n" error:nil];
  ConfigurationDisplaysView *page = [self pageForDocument:doc];
  [page detectAgain];
  NSArray *names = [doc.monitors valueForKey:@"name"];
  XCTAssertEqualObjects(names, (@[@"existing", @"monitor-samsung-s27-1", @"monitor-samsung-s27-2"]), @"\"0\" already names the built-in display, so it is not named twice");
  XCTAssertEqualObjects([doc.monitors[2].value description], @"display: Samsung S27 2560x1440 #2");
  [page detectAgain];
  XCTAssertEqual([doc.monitors count], 3u, @"nothing new to add the second time");
}

- (void)testPageShowsUnnamedScreensAndAddsOneAtATime {
  MWMConfigDocument *doc = [MWMConfigDocument documentFromString:@"monitors:\n  desk-left: \"display: Samsung S27 2560x1440 #1\"\n" error:nil];
  ConfigurationDisplaysView *page = [self pageForDocument:doc];
  NSButton *add = [self buttonTitled:@"Name it" in:page];
  XCTAssertNotNil(add, @"the built-in and the second Samsung have no name yet");
  XCTAssertEqual([[self subviewsOf:page ofClass:[NSButton class]] filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"title == 'Name it'"]].count, 2u);
  [NSApp sendAction:[add action] to:[add target] from:add];
  XCTAssertEqual([doc.monitors count], 2u);
  XCTAssertEqual([[[self subviewsOf:page ofClass:[NSButton class]] filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"title == 'Name it'"]] count], 1u);
}

- (void)testScreensThatAreGoneStayAsRows {
  MWMConfigDocument *doc = [MWMConfigDocument documentFromString:@"monitors:\n  office: \"display: Dell U2723QE 3840x2160\"\n" error:nil];
  ConfigurationDisplaysView *page = [self pageForDocument:doc];
  BOOL found = NO;
  for (NSTextField *label in [self subviewsOf:page ofClass:[NSTextField class]]) if ([[label stringValue] isEqualToString:@"Not connected"]) found = YES;
  XCTAssertTrue(found);
  XCTAssertEqual([doc.monitors count], 1u, @"opening the page never changes the file");
}

- (void)testEveryRowShowsAScreenAndASize {
  MWMConfigDocument *doc = [MWMConfigDocument documentFromString:
      @"monitors:\n  here: \"display: Samsung S27 2560x1440 #1\"\n  gone: \"display: Dell U2723QE 3840x2160\"\n  gone2: \"display: Old Monitor\"\n"
       "  number: \"0\"\n  stale: \"7\"\n  size-ref: 5120x1440\n" error:nil];
  NSMutableArray *texts = [NSMutableArray array];
  for (NSTextField *label in [self subviewsOf:[self pageForDocument:doc] ofClass:[NSTextField class]]) [texts addObject:[label stringValue]];
  for (NSString *expected in @[@"Samsung S27", @"2560x1440", @"Dell U2723QE", @"3840x2160", @"Old Monitor", @"size unknown",
                               @"Built-in display", @"1800x1169", @"Screen number 0", @"No connected screen", @"No screen this size", @"5120x1440"]) {
    XCTAssertTrue([texts containsObject:expected], @"%@", expected);
  }
  XCTAssertEqual([[texts filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"SELF == 'Size'"]] count], 1u, @"one list, one header");
  XCTAssertEqual([[texts filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"SELF == 'Found by'"]] count], 1u);
}

- (void)testRenamingNeedsANewName {
  MWMConfigDocument *doc = [MWMConfigDocument documentFromString:
      @"monitors:\n  a: \"display: built-in\"\n  b: \"display: Samsung S27 2560x1440 #1\"\npositions:\n  half: move 0;0 1;1\n" error:nil];
  ConfigurationDisplaysView *page = [self pageForDocument:doc];
  NSTextField *field = nil;
  for (NSTextField *f in [self subviewsOf:page ofClass:[NSTextField class]]) if ([[f identifier] isEqualToString:@"a"]) field = f;
  [field setStringValue:@"half"];  // taken by a position
  [NSApp sendAction:[field action] to:[field target] from:field];
  XCTAssertEqualObjects(doc.monitors[0].name, @"a");
  [field setStringValue:@"laptop"];
  [NSApp sendAction:[field action] to:[field target] from:field];
  XCTAssertEqualObjects(doc.monitors[0].name, @"laptop");
}

- (void)testAnOldNumberCanBecomeARole {
  MWMConfigDocument *doc = [MWMConfigDocument documentFromString:@"monitors:\n  macbook: \"0\"\n  samsung-size: 5120x1440\n" error:nil];
  ConfigurationDisplaysView *page = [self pageForDocument:doc];
  NSButton *convert = [self buttonTitled:@"Use model" in:page];
  XCTAssertNotNil(convert, @"0 is a screen that's connected");
  [NSApp sendAction:[convert action] to:[convert target] from:convert];
  XCTAssertEqualObjects([doc.monitors[0].value description], @"display: built-in");
  XCTAssertEqualObjects([doc.monitors[1].value description], @"5120x1440", @"sizes are left as they are");
  XCTAssertNil([self buttonTitled:@"Use model" in:page]);
}


#pragma mark - Names in use

static NSString *const kUsed = @"version: 2\n"
                               "monitors:\n  laptop: {display: built-in}\n  desk: {display: Old Monitor 1920x1080}\n  spare: {display: Spare 800x600}\n"
                               "slots:\n  half: {x: 0%, y: 0%, width: 50%, height: 100%}\n"
                               "bindings:\n"
                               "  - key: left\n    mods: [ctrl]\n    action: {type: move, slot: half, screen: laptop}\n"
                               "  - key: right\n    mods: [ctrl]\n    action: {type: throw, screen: laptop}\n"
                               "  - key: up\n    mods: [ctrl]\n    action: {type: move, slot: half, screen: desk}\n";

- (void)testTheDocumentSaysWhereANameIsUsed {
  MWMConfigDocument *doc = [MWMConfigDocument documentFromString:kUsed error:nil];
  MWMNameUses laptop = [doc usesOfName:@"laptop"];
  XCTAssertEqual(laptop.shortcuts, 2u);
  XCTAssertEqual(laptop.slots, 0u);
  XCTAssertEqual([doc usesOfName:@"desk"].shortcuts, 1u);
  MWMNameUses spare = [doc usesOfName:@"spare"];
  XCTAssertEqual(spare.shortcuts + spare.slots + spare.others, 0u);
}

- (void)testRenamingChangesEveryShortcutThatUsesTheName {
  MWMConfigDocument *doc = [MWMConfigDocument documentFromString:kUsed error:nil];
  XCTAssertEqual([doc renameReferencesFrom:@"laptop" to:@"macbook"], 2u, @"two shortcuts changed");
  XCTAssertEqual([doc usesOfName:@"laptop"].shortcuts, 0u);
  XCTAssertEqual([doc usesOfName:@"macbook"].shortcuts, 2u);
}

- (void)testReferencesAreMatchedByModelNumberOrSize {
  MWMDisplayReferenceKind kind;
  MWMDisplay *builtIn = [MWMDisplays displayForReference:@"display: built-in" leftToRight:YES in:self.dock kind:&kind];
  XCTAssertTrue(builtIn.builtIn);
  XCTAssertEqual(kind, MWMDisplayReferenceRole);
  XCTAssertEqual([MWMDisplays displayForReference:@"0" leftToRight:YES in:self.dock kind:&kind], builtIn);
  XCTAssertEqual(kind, MWMDisplayReferenceNumber);
  XCTAssertEqual([MWMDisplays displayForReference:@"1800x1169" leftToRight:YES in:self.dock kind:&kind], builtIn);
  XCTAssertEqual(kind, MWMDisplayReferenceSize);
  XCTAssertNil([MWMDisplays displayForReference:@"next" leftToRight:YES in:self.dock kind:&kind]);
  XCTAssertEqual(kind, MWMDisplayReferenceOther);
  XCTAssertNil([MWMDisplays displayForReference:@"9" leftToRight:YES in:self.dock kind:&kind], @"no ninth screen");
  XCTAssertEqual(kind, MWMDisplayReferenceNumber);
}

- (NSTextField *)nameFieldNamed:(NSString *)name in:(NSView *)page {
  for (NSTextField *field in [self subviewsOf:page ofClass:[NSTextField class]]) if ([[field identifier] isEqualToString:name] && [field isEditable]) return field;
  return nil;
}

- (void)testRenamingAScreenRenamesItWhereItIsUsedAndSaysSo {
  MWMConfigDocument *doc = [MWMConfigDocument documentFromString:kUsed error:nil];
  ConfigurationDisplaysView *page = [self pageForDocument:doc];
  NSTextField *field = [self nameFieldNamed:@"laptop" in:page];
  [field setStringValue:@"macbook"];
  [NSApp sendAction:[field action] to:[field target] from:field];
  XCTAssertEqualObjects(doc.monitors[0].name, @"macbook");
  XCTAssertEqual([doc usesOfName:@"macbook"].shortcuts, 2u, @"both shortcuts follow the new name");
  NSString *note = nil;
  for (NSTextField *label in [self subviewsOf:page ofClass:[NSTextField class]]) if ([[label identifier] isEqualToString:@"displays-note"]) note = [label stringValue];
  XCTAssertTrue([note containsString:@"changed it in 2 places"], @"%@", note);
}

- (void)testANameWithASpaceCannotBeUsed {
  MWMConfigDocument *doc = [MWMConfigDocument documentFromString:kUsed error:nil];
  ConfigurationDisplaysView *page = [self pageForDocument:doc];
  NSTextField *field = [self nameFieldNamed:@"laptop" in:page];
  [field setStringValue:@"my laptop"];
  [NSApp sendAction:[field action] to:[field target] from:field];
  XCTAssertEqualObjects(doc.monitors[0].name, @"laptop");
}

- (NSButton *)removeButtonNamed:(NSString *)name in:(NSView *)page {
  for (NSButton *b in [self subviewsOf:page ofClass:[NSButton class]]) if ([[b identifier] isEqualToString:name] && [[b toolTip] isEqualToString:@"Remove this name"]) return b;
  return nil;
}

// Answers the alert that asks what to use instead: picks an item (by title prefix, or leaves the first) and presses Remove or Cancel.
- (void)answerWith:(NSString *)titlePrefix remove:(BOOL)remove titles:(NSMutableArray *)titles forPage:(ConfigurationDisplaysView *)page {
  page.alertRunner = ^NSModalResponse(MWMAlert *alert) {
    NSPopUpButton *popup = (NSPopUpButton *)alert.accessoryView;
    [titles addObjectsFromArray:[popup itemTitles]];
    if (titlePrefix != nil) for (NSMenuItem *item in popup.itemArray) if ([item.title hasPrefix:titlePrefix]) [popup selectItem:item];
    return remove ? NSAlertSecondButtonReturn : NSAlertFirstButtonReturn;
  };
}

- (NSString *)actionOfBindingForKey:(NSString *)key in:(MWMConfigDocument *)doc {
  for (MWMBindingEntry *binding in doc.bindings) if ([binding.key isEqualToString:key]) return binding.action;
  return nil;
}

- (void)testRemovingANameInUseAsksWhichScreenToUseAndTheDefaultIsTheCurrentOne {
  MWMConfigDocument *doc = [MWMConfigDocument documentFromString:kUsed error:nil];
  ConfigurationDisplaysView *page = [self pageForDocument:doc];
  NSMutableArray *titles = [NSMutableArray array];
  [self answerWith:nil remove:YES titles:titles forPage:page];
  NSButton *remove = [self removeButtonNamed:@"desk" in:page];
  XCTAssertNotNil(remove);
  [NSApp sendAction:[remove action] to:[remove target] from:remove];
  XCTAssertEqualObjects(titles, (@[@"Current screen (the one you are on)", @"laptop", @"spare"]));
  XCTAssertEqualObjects([self actionOfBindingForKey:@"up" in:doc], @"${half}", @"the shortcut keeps its slot and loses the screen");
  XCTAssertEqual([doc.monitors count], 2u);
  NSError *error = nil;
  XCTAssertNotNil([doc resolve:&error], @"nothing names a screen that isn't there: %@", error);
}

- (void)testRemovingANameCanSendItsShortcutsToAnotherScreen {
  MWMConfigDocument *doc = [MWMConfigDocument documentFromString:kUsed error:nil];
  ConfigurationDisplaysView *page = [self pageForDocument:doc];
  [self answerWith:@"laptop" remove:YES titles:nil forPage:page];
  NSButton *remove = [self removeButtonNamed:@"desk" in:page];
  [NSApp sendAction:[remove action] to:[remove target] from:remove];
  XCTAssertEqualObjects([self actionOfBindingForKey:@"up" in:doc], @"${half} ${laptop}");
  XCTAssertEqual([doc usesOfName:@"laptop"].shortcuts, 3u);
}

- (void)testCancellingTheRemovalChangesNothing {
  MWMConfigDocument *doc = [MWMConfigDocument documentFromString:kUsed error:nil];
  ConfigurationDisplaysView *page = [self pageForDocument:doc];
  [self answerWith:@"laptop" remove:NO titles:nil forPage:page];
  NSButton *remove = [self removeButtonNamed:@"desk" in:page];
  [NSApp sendAction:[remove action] to:[remove target] from:remove];
  XCTAssertEqual([doc.monitors count], 3u);
  XCTAssertEqualObjects([self actionOfBindingForKey:@"up" in:doc], @"${half} ${desk}");
}

- (void)testAThrowCannotUseTheCurrentScreenSoOnlyOtherNamesAreOffered {
  MWMConfigDocument *doc = [MWMConfigDocument documentFromString:@"version: 2\n"
      "monitors:\n  laptop: {display: built-in}\n  gone: {display: Dell U2723QE 3840x2160}\n"
      "bindings:\n  - key: right\n    mods: [ctrl]\n    action: {type: throw, screen: gone}\n" error:nil];
  ConfigurationDisplaysView *page = [self pageForDocument:doc];
  NSMutableArray *titles = [NSMutableArray array];
  [self answerWith:nil remove:YES titles:titles forPage:page];
  NSButton *remove = [self removeButtonNamed:@"gone" in:page];
  [NSApp sendAction:[remove action] to:[remove target] from:remove];
  XCTAssertEqualObjects(titles, (@[@"laptop"]), @"a throw needs somewhere to go");
  XCTAssertEqualObjects([self actionOfBindingForKey:@"right" in:doc], @"throw ${laptop}");
}

- (void)testANameNothingElseCanReplaceIsKeptAndSaysWhy {
  MWMConfigDocument *doc = [MWMConfigDocument documentFromString:@"version: 2\n"
      "monitors:\n  gone: {display: Dell U2723QE 3840x2160}\n"
      "bindings:\n  - key: right\n    mods: [ctrl]\n    action: {type: throw, screen: gone}\n" error:nil];
  ConfigurationDisplaysView *page = [self pageForDocument:doc];
  __block NSString *asked = nil;
  page.alertRunner = ^NSModalResponse(MWMAlert *alert) { asked = alert.messageText; return NSAlertFirstButtonReturn; };
  NSButton *remove = [self removeButtonNamed:@"gone" in:page];
  [NSApp sendAction:[remove action] to:[remove target] from:remove];
  XCTAssertEqualObjects(asked, @"“gone” is still in use");
  XCTAssertEqual([doc.monitors count], 1u);
}

- (void)testTheDocumentCanDropAScreenFromMovesAndPushesButNotThrows {
  MWMConfigDocument *doc = [MWMConfigDocument documentFromString:kUsed error:nil];
  XCTAssertTrue([doc canDropScreenReferencesTo:@"desk"]);
  XCTAssertFalse([doc canDropScreenReferencesTo:@"laptop"], @"one of its uses is a throw");
  XCTAssertFalse([doc dropScreenReferencesTo:@"laptop"]);
  XCTAssertEqualObjects([self actionOfBindingForKey:@"left" in:doc], @"${half} ${laptop}", @"a refused drop changes nothing");
}

- (void)testRemovingAnUnusedNameDoesNotAsk {
  MWMConfigDocument *doc = [MWMConfigDocument documentFromString:kUsed error:nil];
  ConfigurationDisplaysView *page = [self pageForDocument:doc];
  __block BOOL asked = NO;
  page.alertRunner = ^NSModalResponse(MWMAlert *alert) { asked = YES; return NSAlertFirstButtonReturn; };
  NSButton *remove = nil;
  for (NSButton *b in [self subviewsOf:page ofClass:[NSButton class]]) if ([[b identifier] isEqualToString:@"spare"] && [b toolTip] != nil) remove = b;
  [NSApp sendAction:[remove action] to:[remove target] from:remove];
  XCTAssertFalse(asked);
  XCTAssertEqual([doc.monitors count], 2u);
}

- (void)testRemoveUnusedKeepsWhatIsUsedOrConnected {
  MWMConfigDocument *doc = [MWMConfigDocument documentFromString:kUsed error:nil];
  ConfigurationDisplaysView *page = [self pageForDocument:doc];
  NSButton *clean = nil;
  for (NSButton *b in [self subviewsOf:page ofClass:[NSButton class]]) if ([[b title] hasPrefix:@"Remove "] && [[b title] hasSuffix:@"unused"]) clean = b;
  XCTAssertEqualObjects([clean title], @"Remove 1 unused");
  [NSApp sendAction:[clean action] to:[clean target] from:clean];
  XCTAssertEqualObjects([doc.monitors valueForKey:@"name"], (@[@"laptop", @"desk"]), @"laptop is connected, desk is used");
}

- (void)testOneScreenIsNeverNamedTwiceByDetecting {
  MWMConfigDocument *doc = [MWMConfigDocument documentFromString:@"monitors:\n  by-number: \"0\"\n  by-model: \"display: built-in\"\n" error:nil];
  ConfigurationDisplaysView *page = [self pageForDocument:doc];
  [page detectAgain];
  XCTAssertFalse([[doc.monitors valueForKey:@"name"] containsObject:@"monitor-built-in"], @"the built-in display already has two names");
}


#pragma mark - One name for a screen

static NSString *const kTwoNames = @"version: 2\n"
    "monitors:\n  laptop: {display: built-in}\n  second: \"0\"\n"
    "slots:\n  half: {x: 0%, y: 0%, width: 50%, height: 100%}\n"
    "bindings:\n  - key: left\n    mods: [ctrl]\n    action: {type: move, slot: half, screen: laptop}\n"
    "  - key: right\n    mods: [ctrl]\n    action: {type: move, slot: half, screen: second}\n";

- (NSArray<NSTextField *> *)nameFieldsIn:(NSView *)page {
  NSMutableArray *fields = [NSMutableArray array];
  for (NSTextField *field in [self subviewsOf:page ofClass:[NSTextField class]]) if ([field isEditable]) [fields addObject:field];
  return fields;
}

- (void)testTwoNamesForOneScreenAreOneRowWithAMergeOffer {
  MWMConfigDocument *doc = [MWMConfigDocument documentFromString:kTwoNames error:nil];
  ConfigurationDisplaysView *page = [self pageForDocument:doc];
  // The built-in display is called "laptop" and "second": one row, with the other name offered as a merge. The two
  // Samsung screens have no name yet and show "Name it"; none of them is listed twice.
  XCTAssertEqualObjects([[self nameFieldsIn:page] valueForKey:@"identifier"], (@[@"laptop"]), @"one editable name for the built-in display");
  XCTAssertEqual([[[self subviewsOf:page ofClass:[NSButton class]] filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"title == 'Name it'"]] count], 2u);
  NSButton *merge = [self buttonTitled:@"Merge into “laptop”" in:page];
  XCTAssertNotNil(merge);
  BOOL says = NO;
  for (NSTextField *label in [self subviewsOf:page ofClass:[NSTextField class]]) if ([[label stringValue] hasPrefix:@"“second” is another name for this screen"]) says = YES;
  XCTAssertTrue(says);
  [NSApp sendAction:[merge action] to:[merge target] from:merge];
  XCTAssertEqualObjects([doc.monitors valueForKey:@"name"], (@[@"laptop"]), @"the other name is gone");
  XCTAssertEqual([doc usesOfName:@"laptop"].shortcuts, 2u, @"and its shortcut follows the screen's own name");
  XCTAssertEqual([doc usesOfName:@"second"].shortcuts, 0u);
  XCTAssertNil([self buttonTitled:@"Merge into “laptop”" in:page]);
}

- (void)testAConnectedScreenCannotBeRemoved {
  MWMConfigDocument *doc = [MWMConfigDocument documentFromString:kUsed error:nil];
  ConfigurationDisplaysView *page = [self pageForDocument:doc];
  NSMutableArray *removable = [NSMutableArray array];
  for (NSButton *button in [self subviewsOf:page ofClass:[NSButton class]]) if ([[button toolTip] isEqualToString:@"Remove this name"]) [removable addObject:[button identifier]];
  XCTAssertEqualObjects([removable sortedArrayUsingSelector:@selector(compare:)], (@[@"desk", @"spare"]), @"only names with no screen here; laptop is connected");
}

@end
