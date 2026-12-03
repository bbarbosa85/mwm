//
//  ConfigurationDisplaysView.m
//  Slate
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

#import "ConfigurationDisplaysView.h"
#import "MWMTheme.h"
#import "MWMComponents.h"
#import "ConfigurationBlockView.h"
#import "MWMConfigDocument.h"
#import "MWMDisplays.h"
#import "MWMAlert.h"

// Column widths shared by the header and every row.
static const CGFloat kNameWidth = 190;
static const CGFloat kScreenWidth = 130;
static const CGFloat kSizeWidth = 80;
static const CGFloat kFoundWidth = 130;
static const CGFloat kUsedWidth = 88;

#pragma mark - Arrangement drawing

// The connected screens, drawn to scale where they sit.
@interface ConfigurationArrangementView : ConfigurationBlockView
@property (copy) NSArray<MWMDisplay *> *displays;
@end

@implementation ConfigurationArrangementView

- (NSSize)intrinsicContentSize {
  return NSMakeSize(NSViewNoIntrinsicMetric, 150);
}

- (void)drawRect:(NSRect)dirtyRect {
  if ([self.displays count] == 0) return;
  CGFloat minX = CGFLOAT_MAX, minY = CGFLOAT_MAX, maxX = -CGFLOAT_MAX, maxY = -CGFLOAT_MAX;
  for (MWMDisplay *d in self.displays) {
    minX = MIN(minX, d.originX); minY = MIN(minY, d.originY);
    maxX = MAX(maxX, d.originX + d.width); maxY = MAX(maxY, d.originY + d.height);
  }
  NSRect area = NSInsetRect([self bounds], 24, 20);
  CGFloat scale = MIN(area.size.width / (maxX - minX), area.size.height / (maxY - minY));
  CGFloat offsetX = area.origin.x + (area.size.width - (maxX - minX) * scale) / 2;
  CGFloat offsetY = area.origin.y + (area.size.height - (maxY - minY) * scale) / 2;
  NSDictionary *nameAttributes = @{NSFontAttributeName: [NSFont systemFontOfSize:12 weight:NSFontWeightMedium], NSForegroundColorAttributeName: [MWMTheme textPrimary]};
  NSDictionary *sizeAttributes = @{NSFontAttributeName: [MWMTheme fontCaption], NSForegroundColorAttributeName: [MWMTheme textSecondary]};
  for (MWMDisplay *d in self.displays) {
    // y grows downward in the model; this view isn't flipped.
    NSRect rect = NSMakeRect(offsetX + (d.originX - minX) * scale,
                             offsetY + (maxY - d.originY - d.height) * scale, d.width * scale, d.height * scale);
    NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:rect xRadius:6 yRadius:6];
    [[[MWMTheme accent] colorWithAlphaComponent:0.12] setFill];
    [path fill];
    [[MWMTheme textTertiary] setStroke];
    [path setLineWidth:1.5];
    [path stroke];
    NSString *title = d.builtIn ? @"Built-in" : d.name;
    NSSize titleSize = [title sizeWithAttributes:nameAttributes];
    NSString *size = [d sizeText];
    NSSize sizeSize = [size sizeWithAttributes:sizeAttributes];
    CGFloat midY = NSMidY(rect);
    [title drawAtPoint:NSMakePoint(NSMidX(rect) - titleSize.width / 2, midY) withAttributes:nameAttributes];
    [size drawAtPoint:NSMakePoint(NSMidX(rect) - sizeSize.width / 2, midY - sizeSize.height - 2) withAttributes:sizeAttributes];
  }
}

@end

#pragma mark - Page

@interface ConfigurationDisplaysView ()
@property (strong) NSStackView *stack;
@property (copy) NSArray<MWMDisplay *> *displays;
@property (copy) NSString *note;   // what the last change did, under the header
@end

@implementation ConfigurationDisplaysView

- (instancetype)initWithFrame:(NSRect)frame {
  self = [super initWithFrame:frame];
  if (self) {
    _displays = @[];
    _stack = [NSStackView stackViewWithViews:@[]];
    [_stack setOrientation:NSUserInterfaceLayoutOrientationVertical];
    [_stack setAlignment:NSLayoutAttributeLeading];
    [_stack setSpacing:MWMSpacingS];
    [_stack setEdgeInsets:NSEdgeInsetsMake(MWMSpacingS, MWMSpacingXL, MWMSpacingXL, MWMSpacingXL)];
    [_stack setTranslatesAutoresizingMaskIntoConstraints:NO];
    NSScrollView *scroll = [MWMComponents scrollViewWithContent:_stack];
    [self addSubview:scroll];
    [MWMComponents pinView:scroll toEdgesOf:self insets:NSEdgeInsetsMake(0, 0, 0, 0)];
  }
  return self;
}

- (void)setDocument:(MWMConfigDocument *)document {
  _document = document;
  self.note = nil;
  [self reload];
}

#pragma mark - Model

- (BOOL)ordersLeftToRight {
  for (MWMConfigEntry *entry in self.document.settings) {
    if ([entry.name isEqualToString:@"orderScreensLeftToRight"]) return ![[[entry.value description] lowercaseString] isEqualToString:@"false"];
  }
  return YES;  // MWM's default
}

- (BOOL)nameIsTaken:(NSString *)name {
  for (NSArray *section in @[self.document.modifiers, self.document.monitors, self.document.positions, self.document.aliases]) {
    for (MWMConfigEntry *entry in section) if ([entry.name isEqualToString:name]) return YES;
  }
  return NO;
}

- (NSString *)freeNameFor:(NSString *)base {
  NSString *name = base;
  for (NSUInteger i = 2; [self nameIsTaken:name]; i++) name = [NSString stringWithFormat:@"%@-%lu", base, (unsigned long)i];
  return name;
}

// The connected display a name finds, whichever way it is written (a model, a number or a size), or nil.
- (MWMDisplay *)displayForEntry:(MWMConfigEntry *)entry kind:(MWMDisplayReferenceKind *)kind {
  return [MWMDisplays displayForReference:[entry.value description] leftToRight:[self ordersLeftToRight] in:self.displays kind:kind];
}

// Connected screens that no name finds yet.
- (NSArray<MWMDisplay *> *)unnamedDisplays {
  NSMutableArray *unnamed = [NSMutableArray arrayWithArray:self.displays];
  for (MWMConfigEntry *entry in self.document.monitors) {
    MWMDisplay *display = [self displayForEntry:entry kind:NULL];
    if (display != nil) [unnamed removeObjectIdenticalTo:display];
  }
  return unnamed;
}

- (void)detectAgain {
  self.displays = [MWMDisplays connected];
  for (MWMDisplay *display in [self unnamedDisplays]) {
    NSString *name = [self freeNameFor:[MWMDisplays suggestedNameForDisplay:display in:self.displays]];
    [self.document.monitors addObject:[MWMConfigEntry entryWithName:name value:[MWMDisplays roleForDisplay:display in:self.displays]]];
  }
  self.note = nil;
  [self.delegate displaysViewDidChangeDocument:self];
  [self reload];
}

#pragma mark - Where a name is used

- (NSUInteger)totalOf:(MWMNameUses)uses { return uses.shortcuts + uses.slots + uses.others; }

- (NSString *)describeUses:(MWMNameUses)uses {
  NSMutableArray *parts = [NSMutableArray array];
  if (uses.shortcuts > 0) [parts addObject:[NSString stringWithFormat:@"%lu shortcut%@", (unsigned long)uses.shortcuts, uses.shortcuts == 1 ? @"" : @"s"]];
  if (uses.slots > 0) [parts addObject:[NSString stringWithFormat:@"%lu slot%@", (unsigned long)uses.slots, uses.slots == 1 ? @"" : @"s"]];
  if (uses.others > 0) [parts addObject:[NSString stringWithFormat:@"%lu other%@", (unsigned long)uses.others, uses.others == 1 ? @"" : @"s"]];
  return [parts componentsJoinedByString:@", "];
}

#pragma mark - Building

- (NSTextField *)labelWithText:(NSString *)text size:(CGFloat)size color:(NSColor *)color weight:(NSFontWeight)weight {
  return [MWMComponents labelWithText:text size:size color:color weight:weight];
}

- (NSButton *)iconButton:(NSString *)symbol tip:(NSString *)tip action:(SEL)action identifier:(NSString *)identifier {
  NSButton *button = [NSButton buttonWithImage:[NSImage imageWithSystemSymbolName:symbol accessibilityDescription:tip] target:self action:action];
  [button setBordered:NO];
  [button setToolTip:tip];
  [button setIdentifier:identifier];
  return button;
}

- (NSTextField *)nameFieldForEntry:(MWMConfigEntry *)entry {
  NSTextField *field = [NSTextField textFieldWithString:entry.name];
  [field setIdentifier:entry.name];
  [field setFont:[MWMTheme fontMono]];
  [field setTarget:self];
  [field setAction:@selector(nameEdited:)];
  [[field cell] setSendsActionOnEndEditing:YES];
  [[field.widthAnchor constraintEqualToConstant:kNameWidth] setActive:YES];
  return field;
}

// A fixed-width text column.
- (NSTextField *)columnText:(NSString *)text width:(CGFloat)width color:(NSColor *)color {
  NSTextField *label = [self labelWithText:text size:12 color:color weight:NSFontWeightRegular];
  [[label.widthAnchor constraintEqualToConstant:width] setActive:YES];
  return label;
}

// A full-width row in fixed columns (name, screen, size, how it is found, where it is used), with the actions on the right.
- (NSView *)rowWithName:(NSView *)name screen:(NSString *)screen size:(NSString *)size found:(NSString *)found uses:(NSString *)uses warn:(BOOL)warn actions:(NSArray<NSView *> *)actions dimmed:(BOOL)dimmed {
  ConfigurationBlockView *block = [[ConfigurationBlockView alloc] init];
  [block setTranslatesAutoresizingMaskIntoConstraints:NO];
  NSTextField *usedLabel = [self columnText:uses width:kUsedWidth color:warn ? [MWMTheme warning] : [MWMTheme textSecondary]];
  NSMutableArray *views = [NSMutableArray arrayWithObjects:name,
      [self columnText:screen width:kScreenWidth color:[MWMTheme textSecondary]],
      [self columnText:size width:kSizeWidth color:[MWMTheme textSecondary]],
      [self columnText:found width:kFoundWidth color:[MWMTheme textSecondary]],
      usedLabel, [MWMComponents spacer], nil];
  [views addObjectsFromArray:actions];
  NSStackView *row = [NSStackView stackViewWithViews:views];
  [row setSpacing:12];
  [row setAlignment:NSLayoutAttributeCenterY];
  [row setTranslatesAutoresizingMaskIntoConstraints:NO];
  [block addSubview:row];
  [NSLayoutConstraint activateConstraints:@[
    [row.leadingAnchor constraintEqualToAnchor:block.leadingAnchor constant:14],
    [row.trailingAnchor constraintEqualToAnchor:block.trailingAnchor constant:-14],
    [row.topAnchor constraintEqualToAnchor:block.topAnchor constant:10],
    [row.bottomAnchor constraintEqualToAnchor:block.bottomAnchor constant:-10],
  ]];
  if (dimmed) [block setAlphaValue:0.7];
  return block;
}

// Column titles that line up with the rows under them.
- (NSView *)columnHeader {
  NSMutableArray *views = [NSMutableArray array];
  for (NSArray *column in @[@[@"Name", @(kNameWidth)], @[@"Screen", @(kScreenWidth)], @[@"Size", @(kSizeWidth)], @[@"Found by", @(kFoundWidth)], @[@"Used by", @(kUsedWidth)]]) {
    [views addObject:[self columnText:column[0] width:[column[1] doubleValue] color:[MWMTheme textTertiary]]];
  }
  NSStackView *header = [NSStackView stackViewWithViews:views];
  [header setSpacing:12];
  [header setEdgeInsets:NSEdgeInsetsMake(0, 14, 0, 14)];
  [header setIdentifier:@"displays-columns"];
  return header;
}

- (void)addFullWidth:(NSView *)view {
  [self.stack addArrangedSubview:view];
  [[view.widthAnchor constraintEqualToAnchor:self.stack.widthAnchor constant:-40] setActive:YES];
}

- (NSView *)headingWithTitle:(NSString *)title note:(NSString *)note accessory:(NSView *)accessory {
  NSTextField *titleLabel = [MWMComponents labelWithText:title font:[MWMTheme fontBodyStrong] color:[MWMTheme textPrimary]];
  NSTextField *noteLabel = [MWMComponents wrappingLabelWithText:note size:11 color:[MWMTheme textSecondary] weight:NSFontWeightRegular];
  [noteLabel setPreferredMaxLayoutWidth:560];
  NSStackView *text = [NSStackView stackViewWithViews:@[titleLabel, noteLabel]];
  [text setOrientation:NSUserInterfaceLayoutOrientationVertical];
  [text setAlignment:NSLayoutAttributeLeading];
  [text setSpacing:MWMSpacingXS];
  NSMutableArray *views = [NSMutableArray arrayWithObjects:text, [MWMComponents spacer], nil];
  if (accessory != nil) [views addObject:accessory];
  NSStackView *heading = [NSStackView stackViewWithViews:views];
  [heading setAlignment:NSLayoutAttributeCenterY];
  [heading setIdentifier:@"displays-heading"];
  return heading;
}

// What the screen is called in the Screen column, and its size.
- (NSString *)screenTextForDisplay:(MWMDisplay *)display { return display.builtIn ? @"Built-in display" : display.name; }

// A screen that isn't connected: what a role says about it, size included.
- (NSArray<NSString *> *)detailsForRole:(NSString *)role {
  NSString *text = [[role substringFromIndex:[@"display:" length]] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
  if ([text caseInsensitiveCompare:@"built-in"] == NSOrderedSame) return @[@"Built-in display", @"size unknown"];
  NSRegularExpression *number = [NSRegularExpression regularExpressionWithPattern:@"\\s+#[0-9]+$" options:0 error:nil];
  text = [number stringByReplacingMatchesInString:text options:0 range:NSMakeRange(0, [text length]) withTemplate:@""];
  NSRegularExpression *size = [NSRegularExpression regularExpressionWithPattern:@"\\s+([0-9]+x[0-9]+)$" options:0 error:nil];
  NSTextCheckingResult *match = [size firstMatchInString:text options:0 range:NSMakeRange(0, [text length])];
  if (match == nil) return @[text, @"size unknown"];
  return @[[text substringToIndex:[match range].location], [text substringWithRange:[match rangeAtIndex:1]]];
}

// How a name finds its screen, in words.
- (NSString *)foundByForEntry:(MWMConfigEntry *)entry kind:(MWMDisplayReferenceKind)kind display:(MWMDisplay *)display {
  NSString *value = [[entry.value description] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
  switch (kind) {
    case MWMDisplayReferenceRole: {
      if (display != nil) {
        if (display.builtIn) return @"Built-in display";
        NSUInteger twins = [MWMDisplays identicalCountForDisplay:display in:self.displays];
        if (twins <= 1) return @"Its model";
        NSString *role = [MWMDisplays roleForDisplay:display in:self.displays];
        NSRange hash = [role rangeOfString:@"#" options:NSBackwardsSearch];
        return [NSString stringWithFormat:@"Model, %@ of %lu", [role substringFromIndex:hash.location + 1], (unsigned long)twins];
      }
      return [[value lowercaseString] hasSuffix:@"built-in"] ? @"Built-in display" : @"Its model";
    }
    case MWMDisplayReferenceNumber: return [NSString stringWithFormat:@"Screen number %@", value];
    case MWMDisplayReferenceSize: return @"Any screen this size";
    case MWMDisplayReferenceOther: return [NSString stringWithFormat:@"“%@”", value];
  }
}

// A connected screen can't be removed, only named, so only a name with no screen has the remove button.
- (NSView *)rowForEntry:(MWMConfigEntry *)entry display:(MWMDisplay *)display kind:(MWMDisplayReferenceKind)kind {
  MWMNameUses uses = [self.document usesOfName:entry.name];
  NSUInteger total = [self totalOf:uses];
  NSString *screen, *size;
  if (display != nil) { screen = [self screenTextForDisplay:display]; size = [display sizeText]; }
  else if (kind == MWMDisplayReferenceRole) { NSArray *details = [self detailsForRole:[entry.value description]]; screen = details[0]; size = details[1]; }
  else if (kind == MWMDisplayReferenceSize) { screen = @"No screen this size"; size = [[entry.value description] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]]; }
  else { screen = @"No connected screen"; size = @"—"; }
  NSMutableArray *actions = [NSMutableArray array];
  if (display != nil && kind == MWMDisplayReferenceNumber) {
    NSButton *convert = [NSButton buttonWithTitle:@"Use model" target:self action:@selector(convertEntry:)];
    [convert setIdentifier:entry.name];
    [convert setToolTip:[NSString stringWithFormat:@"Find %@ by its model instead of its number, which changes when you plug or unplug a screen", display.builtIn ? @"the built-in display" : display.name]];
    [actions addObject:convert];
  }
  if (display == nil) [actions addObject:[self iconButton:@"minus.circle" tip:@"Remove this name" action:@selector(removeEntry:) identifier:entry.name]];
  NSView *row = [self rowWithName:[self nameFieldForEntry:entry] screen:screen size:size found:[self foundByForEntry:entry kind:kind display:display]
                            uses:total > 0 ? [self describeUses:uses] : @"Not used" warn:total > 0 && display == nil actions:actions dimmed:display == nil];
  if (total > 0) [row setToolTip:[NSString stringWithFormat:@"Used by %@", [self describeUses:uses]]];
  return row;
}

- (MWMConfigEntry *)primaryEntryAmong:(NSArray<MWMConfigEntry *> *)entries kinds:(NSDictionary<NSString *, NSNumber *> *)kinds {
  for (MWMConfigEntry *entry in entries) if ([kinds[entry.name] integerValue] == MWMDisplayReferenceRole) return entry;
  return entries[0];
}

// "Also called second (screen number 1)" under the screen's own row, with a button that makes it one name.
- (NSView *)mergeLineForEntry:(MWMConfigEntry *)extra into:(MWMConfigEntry *)primary kind:(MWMDisplayReferenceKind)kind {
  MWMNameUses uses = [self.document usesOfName:extra.name];
  NSString *how = kind == MWMDisplayReferenceNumber ? [NSString stringWithFormat:@"it finds the screen by its number, %@", [[extra.value description] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]]]
                : kind == MWMDisplayReferenceSize ? @"it finds the screen by its size" : @"it finds the screen by its model";
  NSString *used = [self totalOf:uses] > 0 ? [NSString stringWithFormat:@"; used by %@", [self describeUses:uses]] : @"";
  NSTextField *label = [self labelWithText:[NSString stringWithFormat:@"“%@” is another name for this screen (%@%@).", extra.name, how, used] size:12 color:[MWMTheme textSecondary] weight:NSFontWeightRegular];
  NSButton *merge = [NSButton buttonWithTitle:[NSString stringWithFormat:@"Merge into “%@”", primary.name] target:self action:@selector(mergeEntry:)];
  [merge setIdentifier:extra.name];
  [merge setToolTip:[NSString stringWithFormat:@"Keep one name for this screen: shortcuts and slots that use “%@” will use “%@” instead, and “%@” is removed", extra.name, primary.name, extra.name]];
  NSStackView *line = [NSStackView stackViewWithViews:@[label, [MWMComponents spacer], merge]];
  [line setAlignment:NSLayoutAttributeCenterY];
  [line setEdgeInsets:NSEdgeInsetsMake(0, 28, 0, 14)];
  return line;
}

- (void)reload {
  for (NSView *view in [[self.stack arrangedSubviews] copy]) {
    [self.stack removeArrangedSubview:view];
    [view removeFromSuperview];
  }
  if (self.document == nil) return;
  self.displays = [MWMDisplays connected];

  // Top: what was detected, and the button to look again.
  NSString *count = [NSString stringWithFormat:@"%lu screen%@ connected", (unsigned long)[self.displays count], [self.displays count] == 1 ? @"" : @"s"];
  NSTextField *status = [self labelWithText:count size:12 color:[MWMTheme textSecondary] weight:NSFontWeightRegular];   // quiet: the sections carry the titles
  NSButton *detect = [NSButton buttonWithTitle:@"Detect Again" target:self action:@selector(detectPressed:)];
  [detect setToolTip:@"Look at the connected screens again and name any that aren't named yet"];
  NSStackView *header = [NSStackView stackViewWithViews:@[status, [MWMComponents spacer], detect]];
  [header setAlignment:NSLayoutAttributeCenterY];
  [self addFullWidth:header];
  if ([self.note length] > 0) {
    NSTextField *note = [MWMComponents wrappingLabelWithText:self.note size:12 color:[MWMTheme success] weight:NSFontWeightRegular];
    [note setIdentifier:@"displays-note"];
    [self addFullWidth:note];
  }

  ConfigurationArrangementView *arrangement = [[ConfigurationArrangementView alloc] init];
  arrangement.displays = self.displays;
  [arrangement setTranslatesAutoresizingMaskIntoConstraints:NO];
  [self addFullWidth:arrangement];

  // Sort the names: each one finds a connected screen, or none.
  NSMutableDictionary<NSNumber *, NSMutableArray *> *byDisplay = [NSMutableDictionary dictionary];
  NSMutableArray *notConnected = [NSMutableArray array];
  NSMutableDictionary<NSString *, NSNumber *> *kinds = [NSMutableDictionary dictionary];
  for (MWMConfigEntry *entry in self.document.monitors) {
    MWMDisplayReferenceKind kind;
    MWMDisplay *display = [self displayForEntry:entry kind:&kind];
    kinds[entry.name] = @(kind);
    NSUInteger at = display != nil ? [self.displays indexOfObjectIdenticalTo:display] : NSNotFound;
    if (at == NSNotFound) { [notConnected addObject:entry]; continue; }
    if (byDisplay[@(at)] == nil) byDisplay[@(at)] = [NSMutableArray array];
    [byDisplay[@(at)] addObject:entry];
  }

  // One list, connected screens first, in the order they sit. A screen without a name offers to get one.
  [self addFullWidth:[self headingWithTitle:@"Your screens" note:@"Each screen has one name. Shortcuts and slots use it to pick the screen." accessory:nil]];
  [self addFullWidth:[self columnHeader]];
  for (NSUInteger i = 0; i < [self.displays count]; i++) {
    MWMDisplay *display = self.displays[i];
    NSArray *entries = byDisplay[@(i)];
    if ([entries count] == 0) {
      NSButton *add = [NSButton buttonWithTitle:@"Name it" target:self action:@selector(addDisplay:)];
      [add setIdentifier:[MWMDisplays roleForDisplay:display in:self.displays]];
      NSTextField *name = [self labelWithText:[MWMDisplays suggestedNameForDisplay:display in:self.displays] size:12 color:[MWMTheme textTertiary] weight:NSFontWeightRegular];
      [name setFont:[MWMTheme fontMono]];
      [[name.widthAnchor constraintEqualToConstant:kNameWidth] setActive:YES];
      [self addFullWidth:[self rowWithName:name screen:[self screenTextForDisplay:display] size:[display sizeText] found:@"No name yet" uses:@"" warn:NO actions:@[add] dimmed:NO]];
      continue;
    }
    // One name for the screen: the one written as a model if there is one, else the first. Any others are the same
    // screen under another name, and are offered as a merge instead of being listed as screens of their own.
    MWMConfigEntry *primary = [self primaryEntryAmong:entries kinds:kinds];
    [self addFullWidth:[self rowForEntry:primary display:display kind:(MWMDisplayReferenceKind)[kinds[primary.name] integerValue]]];
    for (MWMConfigEntry *extra in entries) {
      if (extra == primary) continue;
      [self addFullWidth:[self mergeLineForEntry:extra into:primary kind:(MWMDisplayReferenceKind)[kinds[extra.name] integerValue]]];
    }
  }

  // Names with no connected screen: left over from another computer, an import or an example. They are kept, and
  // shortcuts that use them act on the screen you are on.
  if ([notConnected count] > 0) {
    NSUInteger unused = 0;
    for (MWMConfigEntry *entry in notConnected) if ([self totalOf:[self.document usesOfName:entry.name]] == 0) unused++;
    NSButton *clean = nil;
    if (unused > 0) {
      clean = [NSButton buttonWithTitle:[NSString stringWithFormat:@"Remove %lu unused", (unsigned long)unused] target:self action:@selector(removeUnused:)];
      [clean setToolTip:@"Remove the names below that no shortcut or slot uses"];
    }
    [self addFullWidth:[self headingWithTitle:@"Not connected" note:@"These names have no screen on this Mac right now (from another computer, an import or an example). A shortcut that uses one acts on the screen you are on." accessory:clean]];
    for (MWMConfigEntry *entry in notConnected) [self addFullWidth:[self rowForEntry:entry display:nil kind:(MWMDisplayReferenceKind)[kinds[entry.name] integerValue]]];
  }
  [self spaceTheSections];
}

// Room: a little under a title and its column names, a lot before a new section.
- (void)spaceTheSections {
  NSArray *views = [self.stack arrangedSubviews];
  for (NSUInteger i = 0; i < [views count]; i++) {
    NSView *view = views[i];
    if ([[view identifier] isEqualToString:@"displays-heading"]) {
      if (i > 0) [self.stack setCustomSpacing:MWMSpacingXL afterView:views[i - 1]];
      [self.stack setCustomSpacing:MWMSpacingM afterView:view];
    } else if ([[view identifier] isEqualToString:@"displays-columns"]) {
      [self.stack setCustomSpacing:MWMSpacingXS afterView:view];
    }
  }
  if ([views count] > 0) [self.stack setCustomSpacing:MWMSpacingL afterView:views[0]];   // under the status line
}

#pragma mark - Actions

- (MWMConfigEntry *)monitorNamed:(NSString *)name {
  for (MWMConfigEntry *entry in self.document.monitors) if ([entry.name isEqualToString:name]) return entry;
  return nil;
}

- (void)detectPressed:(id)sender {
  [self detectAgain];
}

- (void)addDisplay:(NSButton *)button {
  for (MWMDisplay *display in self.displays) {
    if (![[MWMDisplays roleForDisplay:display in:self.displays] isEqualToString:[button identifier]]) continue;
    NSString *name = [self freeNameFor:[MWMDisplays suggestedNameForDisplay:display in:self.displays]];
    [self.document.monitors addObject:[MWMConfigEntry entryWithName:name value:[button identifier]]];
    break;
  }
  self.note = nil;
  [self.delegate displaysViewDidChangeDocument:self];
  [self reload];
}

- (NSModalResponse)run:(MWMAlert *)alert {
  if (self.alertRunner != nil) return self.alertRunner(alert);
  return [alert runModal];
}

// Removing a name that something uses: ask which screen they use from now on, the screen you are on or another name.
- (void)removeEntry:(NSButton *)button {
  MWMConfigEntry *entry = [self monitorNamed:[button identifier]];
  if (entry == nil) return;
  MWMNameUses uses = [self.document usesOfName:entry.name];
  NSString *replacement = nil;   // nil: nothing used it; @"": the screen you are on; otherwise another name
  if ([self totalOf:uses] > 0) {
    NSMutableArray<NSString *> *titles = [NSMutableArray array], *values = [NSMutableArray array];
    if ([self.document canDropScreenReferencesTo:entry.name]) { [titles addObject:@"Current screen (the one you are on)"]; [values addObject:@""]; }
    for (MWMConfigEntry *other in self.document.monitors) {
      if (other == entry) continue;
      [titles addObject:other.name];
      [values addObject:other.name];
    }
    if ([titles count] == 0) {
      MWMAlert *alert = [MWMAlert alert];
      [alert setKind:MWMAlertKindWarning];
      [alert setMessageText:[NSString stringWithFormat:@"“%@” is still in use", entry.name]];
      [alert setInformativeText:[NSString stringWithFormat:@"It is used by %@, and there is no other screen name for them to use. Change those first, then remove the name.", [self describeUses:uses]]];
      [alert addButtonWithTitle:@"OK"];
      [self run:alert];
      return;
    }
    NSPopUpButton *popup = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(0, 0, 300, 26) pullsDown:NO];
    for (NSUInteger i = 0; i < [titles count]; i++) { [popup addItemWithTitle:titles[i]]; [[popup lastItem] setRepresentedObject:values[i]]; }
    [popup setIdentifier:@"replacement"];
    MWMAlert *alert = [MWMAlert alert];
    [alert setKind:MWMAlertKindDanger];
    [alert setMessageText:[NSString stringWithFormat:@"Remove “%@”?", entry.name]];
    [alert setInformativeText:[NSString stringWithFormat:@"It is used by %@. Choose the screen they use instead.", [self describeUses:uses]]];
    [alert setAccessoryView:popup];
    [alert addButtonWithTitle:@"Cancel"];
    [alert addDestructiveButtonWithTitle:@"Remove"];
    if ([self run:alert] == NSAlertFirstButtonReturn) return;
    replacement = [[popup selectedItem] representedObject];
    if ([replacement length] == 0) [self.document dropScreenReferencesTo:entry.name];
    else [self.document renameReferencesFrom:entry.name to:replacement];
  }
  [self.document.monitors removeObjectIdenticalTo:entry];
  self.note = replacement == nil ? nil
            : [NSString stringWithFormat:@"Removed “%@”. %@ now use %@.", entry.name, [self describeUses:uses], [replacement length] == 0 ? @"the screen you are on" : [NSString stringWithFormat:@"“%@”", replacement]];
  [self.delegate displaysViewDidChangeDocument:self];
  [self reload];
}

// The screen a name finds goes by one name: shortcuts that used this one use the screen's own name, and this one goes.
- (void)mergeEntry:(NSButton *)button {
  MWMConfigEntry *extra = [self monitorNamed:[button identifier]];
  MWMDisplayReferenceKind kind;
  MWMDisplay *display = extra != nil ? [self displayForEntry:extra kind:&kind] : nil;
  if (display == nil) return;
  NSMutableArray *entries = [NSMutableArray array];
  NSMutableDictionary *kinds = [NSMutableDictionary dictionary];
  for (MWMConfigEntry *entry in self.document.monitors) {
    MWMDisplayReferenceKind entryKind;
    if ([self displayForEntry:entry kind:&entryKind] == display) { [entries addObject:entry]; kinds[entry.name] = @(entryKind); }
  }
  MWMConfigEntry *primary = [self primaryEntryAmong:entries kinds:kinds];
  if (primary == extra) return;
  NSUInteger changed = [self.document renameReferencesFrom:extra.name to:primary.name];
  NSString *gone = extra.name;
  [self.document.monitors removeObjectIdenticalTo:extra];
  self.note = changed == 0 ? [NSString stringWithFormat:@"Merged “%@” into “%@”.", gone, primary.name]
                           : [NSString stringWithFormat:@"Merged “%@” into “%@”, and changed it in %lu place%@.", gone, primary.name, (unsigned long)changed, changed == 1 ? @"" : @"s"];
  [self.delegate displaysViewDidChangeDocument:self];
  [self reload];
}

- (void)removeUnused:(id)sender {
  NSMutableArray *gone = [NSMutableArray array];
  for (MWMConfigEntry *entry in self.document.monitors) {
    if ([self displayForEntry:entry kind:NULL] == nil && [self totalOf:[self.document usesOfName:entry.name]] == 0) [gone addObject:entry];
  }
  for (MWMConfigEntry *entry in gone) [self.document.monitors removeObjectIdenticalTo:entry];
  self.note = [NSString stringWithFormat:@"Removed %lu unused name%@.", (unsigned long)[gone count], [gone count] == 1 ? @"" : @"s"];
  [self.delegate displaysViewDidChangeDocument:self];
  [self reload];
}

- (void)convertEntry:(NSButton *)button {
  MWMConfigEntry *entry = [self monitorNamed:[button identifier]];
  NSInteger number = [[entry.value description] integerValue];
  MWMDisplay *display = [MWMDisplays displayForNumber:number leftToRight:[self ordersLeftToRight] in:self.displays];
  if (entry == nil || display == nil) return;
  entry.value = [MWMDisplays roleForDisplay:display in:self.displays];
  self.note = nil;
  [self.delegate displaysViewDidChangeDocument:self];
  [self reload];
}

// A name can't hold what ends a reference or splits a word.
- (BOOL)nameIsWritable:(NSString *)name {
  return [name rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@" \t\n${};:'\""]].location == NSNotFound;
}

- (void)nameEdited:(NSTextField *)field {
  MWMConfigEntry *entry = [self monitorNamed:[field identifier]];
  NSString *name = [[field stringValue] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
  if (entry == nil || [name isEqualToString:entry.name]) return;
  if ([name length] == 0 || [self nameIsTaken:name] || ![self nameIsWritable:name]) {  // a name is needed, and must be new
    NSBeep();
    [field setStringValue:entry.name];
    return;
  }
  NSString *old = entry.name;
  NSUInteger changed = [self.document renameReferencesFrom:old to:name];
  entry.name = name;
  [field setIdentifier:name];
  self.note = changed == 0 ? [NSString stringWithFormat:@"Renamed “%@” to “%@”. Nothing used it yet.", old, name]
                           : [NSString stringWithFormat:@"Renamed “%@” to “%@”, and changed it in %lu place%@.", old, name, (unsigned long)changed, changed == 1 ? @"" : @"s"];
  [self.delegate displaysViewDidChangeDocument:self];
  [self reload];
}

@end
