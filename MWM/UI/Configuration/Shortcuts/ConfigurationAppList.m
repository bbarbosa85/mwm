//
//  ConfigurationAppList.m
//
//  This program is free software: you can redistribute it and/or modify
//  it under the terms of the GNU General Public License as published by
//  the Free Software Foundation, either version 3 of the License, or
//  (at your option) any later version.
//

#import "ConfigurationAppList.h"
#import "MWMTheme.h"

static const CGFloat kRowHeight = 38, kSearchHeight = 28, kGap = 6, kVisibleRows = 6, kNoteHeight = 34;

// One row: a radio dot, the app's icon, its name. The last one is the custom row.
@interface AppRow : NSButton
@property (assign) BOOL chosen;
@property (assign) BOOL last;
@property (assign) BOOL custom;
@property (assign) BOOL editing;     // the custom row, open as a field
@property (copy) NSString *line1;
@property (copy, nullable) NSString *path;
@property (copy) NSString *name;
@end

@implementation AppRow
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }
- (void)drawRect:(NSRect)dirtyRect {
  NSColor *accent = [MWMTheme accent];
  NSRect bounds = self.bounds;
  if (self.chosen) { [[MWMTheme tint:accent opacity:0.12] setFill]; NSRectFillUsingOperation(bounds, NSCompositingOperationSourceOver); }
  if (!self.last) { [[MWMTheme stroke] setFill]; NSRectFillUsingOperation(NSMakeRect(0, NSHeight(bounds) - 1, NSWidth(bounds), 1), NSCompositingOperationSourceOver); }
  NSRect dot = NSMakeRect(14, (NSHeight(bounds) - 14) / 2, 14, 14);
  NSBezierPath *ring = [NSBezierPath bezierPathWithOvalInRect:NSInsetRect(dot, 0.75, 0.75)];
  [ring setLineWidth:1.5];
  [(self.chosen ? accent : [MWMTheme textTertiary]) setStroke]; [ring stroke];
  if (self.chosen) { [accent setFill]; [[NSBezierPath bezierPathWithOvalInRect:NSInsetRect(dot, 4, 4)] fill]; }
  NSImage *image = nil;
  if (self.custom) {
    NSImage *symbol = [NSImage imageWithSystemSymbolName:@"pencil" accessibilityDescription:nil];
    NSImageSymbolConfiguration *config = [[NSImageSymbolConfiguration configurationWithPointSize:14 weight:NSFontWeightRegular] configurationByApplyingConfiguration:[NSImageSymbolConfiguration configurationWithPaletteColors:@[self.chosen ? accent : [MWMTheme textSecondary]]]];
    image = [symbol imageWithSymbolConfiguration:config];
  } else if (self.path != nil) {
    image = [[NSWorkspace sharedWorkspace] iconForFile:self.path];
  }
  if (image != nil) {
    NSSize s = self.custom ? [image size] : NSMakeSize(22, 22);
    [image drawInRect:NSMakeRect(44 + (22 - s.width) / 2, (NSHeight(bounds) - s.height) / 2, s.width, s.height) fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1 respectFlipped:YES hints:nil];
  }
  if (self.editing) return;   // the text field draws the name
  NSMutableParagraphStyle *left = [[NSMutableParagraphStyle alloc] init];
  [left setLineBreakMode:NSLineBreakByTruncatingTail];
  NSColor *color = self.custom && !self.chosen ? [MWMTheme textSecondary] : (self.chosen ? accent : [MWMTheme textPrimary]);
  NSDictionary *attrs = @{NSFontAttributeName: self.chosen ? [MWMTheme fontBodyStrong] : [MWMTheme fontBody], NSForegroundColorAttributeName: color, NSParagraphStyleAttributeName: left};
  CGFloat h = [self.line1 sizeWithAttributes:attrs].height;
  [self.line1 drawInRect:NSMakeRect(78, (NSHeight(bounds) - h) / 2, NSWidth(bounds) - 78 - 40, h) withAttributes:attrs];
  if (self.chosen && self.custom) {
    NSImage *check = [NSImage imageWithSystemSymbolName:@"checkmark" accessibilityDescription:nil];
    check = [check imageWithSymbolConfiguration:[[NSImageSymbolConfiguration configurationWithPointSize:12 weight:NSFontWeightSemibold] configurationByApplyingConfiguration:[NSImageSymbolConfiguration configurationWithPaletteColors:@[accent]]]];
    NSSize s = [check size];
    [check drawInRect:NSMakeRect(NSWidth(bounds) - 14 - s.width, (NSHeight(bounds) - s.height) / 2, s.width, s.height) fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1 respectFlipped:YES hints:nil];
  }
}
@end

@interface AppFlippedView : NSView
@end
@implementation AppFlippedView
- (BOOL)isFlipped { return YES; }
@end

@interface ConfigurationAppList () <NSSearchFieldDelegate, NSTextFieldDelegate>
@property (strong) NSSearchField *search;
@property (strong) NSView *card;
@property (strong) NSScrollView *scroll;
@property (strong) NSView *document;
@property (strong) NSMutableArray<AppRow *> *rows;
@property (strong) AppRow *customRow;
@property (strong) NSTextField *customField;
@property (strong) NSTextField *note;
@property (strong) NSButton *clearButton;
@property (assign) NSUInteger visibleCount;
@property (assign, readwrite) BOOL customMode;
@end

@implementation ConfigurationAppList
@synthesize query = _query;
- (void)setQuery:(NSString *)query { _query = [query copy] ?: @""; [self.search setStringValue:_query]; [self rebuild]; }

+ (NSArray<NSDictionary *> *)installedApplications {
  NSMutableDictionary<NSString *, NSString *> *found = [NSMutableDictionary dictionary];
  for (NSString *folder in @[@"/Applications", @"/System/Applications", @"/Applications/Utilities", [@"~/Applications" stringByExpandingTildeInPath]]) {
    for (NSString *file in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:folder error:nil]) {
      if ([file hasSuffix:@".app"]) {
        NSString *name = [file stringByDeletingPathExtension];
        if (found[name] == nil) found[name] = [folder stringByAppendingPathComponent:file];
      }
    }
  }
  NSMutableArray *apps = [NSMutableArray array];
  for (NSString *name in [[found allKeys] sortedArrayUsingSelector:@selector(localizedCaseInsensitiveCompare:)]) [apps addObject:@{@"name": name, @"path": found[name]}];
  return apps;
}

+ (instancetype)listSelecting:(NSString *)selected {
  ConfigurationAppList *list = [[ConfigurationAppList alloc] initWithFrame:NSZeroRect];
  list.apps = [self installedApplications];
  [list setSelected:selected];
  return list;
}

- (instancetype)initWithFrame:(NSRect)frame {
  if ((self = [super initWithFrame:frame])) {
    [self setTranslatesAutoresizingMaskIntoConstraints:NO];
    [self setIdentifier:@"app-list"];
    _apps = @[]; _selected = @""; _query = @""; _rows = [NSMutableArray array];
    _search = [[NSSearchField alloc] initWithFrame:NSZeroRect];
    [_search setPlaceholderString:@"Search apps"];
    [_search setIdentifier:@"app-search"];
    [_search setFont:[MWMTheme fontBody]];
    [_search setDelegate:self];
    [self addSubview:_search];
    _card = [[AppFlippedView alloc] init];
    [_card setWantsLayer:YES];
    [_card.layer setCornerRadius:MWMRadiusM];
    [_card.layer setMasksToBounds:YES];
    [_card.layer setBorderWidth:1];
    [self addSubview:_card];
    _scroll = [[NSScrollView alloc] initWithFrame:NSZeroRect];
    [_scroll setHasVerticalScroller:YES];
    [_scroll setScrollerStyle:NSScrollerStyleOverlay];
    [_scroll setAutohidesScrollers:YES];
    [_scroll setDrawsBackground:NO];
    [_scroll setBorderType:NSNoBorder];
    _document = [[AppFlippedView alloc] init];
    [_scroll setDocumentView:_document];
    [_card addSubview:_scroll];
    _note = [NSTextField wrappingLabelWithString:@"An app name, or a command, exactly as macOS knows it. Clicking any app above goes back to the list."];
    [_note setFont:[MWMTheme fontSmall]];
    [_note setTextColor:[MWMTheme textSecondary]];
    [_note setIdentifier:@"app-custom-note"];
    [_note setHidden:YES];
    [self addSubview:_note];
    [[self.widthAnchor constraintGreaterThanOrEqualToConstant:300] setActive:YES];
  }
  return self;
}

- (BOOL)isFlipped { return YES; }
- (void)viewDidChangeEffectiveAppearance {
  [super viewDidChangeEffectiveAppearance];
  [self.card.layer setBorderColor:[[MWMTheme stroke] CGColor]];
  [self.card.layer setBackgroundColor:[[MWMTheme surface] CGColor]];
}

- (NSArray<NSDictionary *> *)matches {
  if ([self.query length] == 0) return self.apps;
  NSMutableArray *out = [NSMutableArray array];
  for (NSDictionary *app in self.apps) if ([app[@"name"] rangeOfString:self.query options:NSCaseInsensitiveSearch].location != NSNotFound) [out addObject:app];
  return out;
}

- (BOOL)isInstalled:(NSString *)name {
  for (NSDictionary *app in self.apps) if ([app[@"name"] isEqualToString:name]) return YES;
  return NO;
}

- (void)setApps:(NSArray<NSDictionary *> *)apps { _apps = [apps copy]; [self rebuild]; }
- (void)setSelected:(NSString *)selected {
  _selected = [selected copy] ?: @"";
  // A saved name that isn't an installed app opens on the custom row.
  _customMode = [_selected length] > 0 && ![self isInstalled:_selected] && [self.apps count] > 0;
  [self rebuild];
}

- (NSSize)intrinsicContentSize {
  CGFloat list = MIN(MAX(self.visibleCount, 1), kVisibleRows) * kRowHeight;
  CGFloat top = kSearchHeight + kGap;
  return NSMakeSize(NSViewNoIntrinsicMetric, top + list + kRowHeight + (self.customMode ? kGap + kNoteHeight : 0));
}

- (AppRow *)rowNamed:(NSString *)name path:(NSString *)path {
  AppRow *row = [[AppRow alloc] initWithFrame:NSZeroRect];
  [row setBordered:NO]; [row setTitle:@""];
  [row setTarget:self]; [row setAction:@selector(appClicked:)];
  row.line1 = name; row.name = name; row.path = path;
  row.chosen = !self.customMode && [name isEqualToString:self.selected];
  [row setIdentifier:[@"app-" stringByAppendingString:name]];
  [row setAccessibilityLabel:name];
  return row;
}

- (void)rebuild {
  if (self.rows == nil) return;
  for (AppRow *row in self.rows) [row removeFromSuperview];
  [self.rows removeAllObjects];
  [self.customRow removeFromSuperview];
  [self.customField removeFromSuperview];
  NSArray *matches = [self matches];
  self.visibleCount = [matches count];
  CGFloat y = 0;
  AppRow *selectedRow = nil;
  for (NSDictionary *app in matches) {
    AppRow *row = [self rowNamed:app[@"name"] path:app[@"path"]];
    [row setFrame:NSMakeRect(0, y, 100, kRowHeight)];
    [self.document addSubview:row]; [self.rows addObject:row];
    if (row.chosen) selectedRow = row;
    y += kRowHeight;
  }
  if ([matches count] == 0) self.visibleCount = 1;
  [self.document setFrameSize:NSMakeSize(NSWidth(self.document.frame), MAX(y, kRowHeight))];
  [[self.rows lastObject] setLast:YES];
  // The last row: custom name.
  AppRow *custom = [[AppRow alloc] initWithFrame:NSZeroRect];
  [custom setBordered:NO]; [custom setTitle:@""];
  [custom setTarget:self]; [custom setAction:@selector(customClicked:)];
  custom.custom = YES; custom.last = YES; custom.editing = self.customMode;
  custom.chosen = self.customMode;
  BOOL nothing = [matches count] == 0 && [self.query length] > 0;
  custom.line1 = nothing ? [NSString stringWithFormat:@"Use “%@” as a custom name", self.query] : (self.customMode && [self.selected length] > 0 ? self.selected : @"Custom app name…");
  [custom setIdentifier:@"app-custom"];
  [custom setAccessibilityLabel:@"Custom app name"];
  [self.card addSubview:custom];
  self.customRow = custom;
  if (self.customMode) {
    NSTextField *field = [NSTextField textFieldWithString:self.selected ?: @""];
    [field setFont:[MWMTheme fontBody]];
    [field setPlaceholderString:@"Application name or command"];
    [field setIdentifier:@"app-custom-field"];
    [field setDelegate:self];
    [field setBezeled:NO]; [field setDrawsBackground:NO]; [field setFocusRingType:NSFocusRingTypeNone];
    [custom addSubview:field];
    self.customField = field;
    NSButton *clear = [NSButton buttonWithImage:[NSImage imageWithSystemSymbolName:@"xmark.circle.fill" accessibilityDescription:@"Clear the name"] target:self action:@selector(clearCustom:)];
    [clear setBordered:NO]; [clear setImagePosition:NSImageOnly];
    [clear setContentTintColor:[MWMTheme textTertiary]];
    [clear setIdentifier:@"app-custom-clear"];
    [clear setToolTip:@"Clear the name"];
    [clear setHidden:[self.selected length] == 0];
    [custom addSubview:clear];
    self.clearButton = clear;
  } else {
    self.customField = nil;
  }
  [self.note setHidden:!self.customMode];
  [self.card.layer setBorderColor:[[MWMTheme stroke] CGColor]];
  [self.card.layer setBackgroundColor:[[MWMTheme surface] CGColor]];
  [self invalidateIntrinsicContentSize];
  [self setNeedsLayout:YES];
  [self layoutSubtreeIfNeeded];
  if (selectedRow != nil) [self.document scrollRectToVisible:selectedRow.frame];
}

- (void)layout {
  [super layout];
  CGFloat width = NSWidth(self.bounds);
  CGFloat top = kSearchHeight + kGap;
  [self.search setFrame:NSMakeRect(0, 0, width, kSearchHeight)];
  CGFloat list = MIN(MAX(self.visibleCount, 1), kVisibleRows) * kRowHeight;
  [self.card setFrame:NSMakeRect(0, top, width, list + kRowHeight)];
  [self.scroll setFrame:NSMakeRect(0, 0, width, list)];
  [self.document setFrameSize:NSMakeSize(width, MAX([self.rows count] * kRowHeight, kRowHeight))];
  CGFloat y = 0;
  for (AppRow *row in self.rows) { [row setFrame:NSMakeRect(0, y, width, kRowHeight)]; y += kRowHeight; }
  [self.customRow setFrame:NSMakeRect(0, list, width, kRowHeight)];
  if (self.customField != nil) [self.customField setFrame:NSMakeRect(78, (kRowHeight - 22) / 2, width - 78 - 40, 22)];
  [self.clearButton setFrame:NSMakeRect(width - 14 - 18, (kRowHeight - 18) / 2, 18, 18)];
  [self.note setFrame:NSMakeRect(0, top + list + kRowHeight + kGap, width, kNoteHeight)];
}

#pragma mark - Actions

- (void)appClicked:(AppRow *)row {
  _customMode = NO;
  [self choose:row.name];
}

- (void)choose:(NSString *)name {
  _selected = [name copy];
  [self rebuild];
  if (self.onChoose) self.onChoose(name);
}

- (void)customClicked:(AppRow *)row {
  if (self.customMode) { [self.window makeFirstResponder:self.customField]; return; }
  BOOL nothing = [[self matches] count] == 0 && [self.query length] > 0;
  NSString *start = nothing ? self.query : @"";
  _customMode = YES;
  _selected = start;
  [self rebuild];
  [self.window makeFirstResponder:self.customField];
  if (self.onType) self.onType(start);
}

- (void)controlTextDidChange:(NSNotification *)note {
  if (note.object == self.search) {
    self.query = [self.search stringValue];
    [self rebuild];
  } else if (note.object == self.customField) {
    _selected = [[self.customField stringValue] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    [self.clearButton setHidden:[_selected length] == 0];
    if (self.onType) self.onType(_selected);
  }
}

- (void)clearCustom:(id)sender {
  [self.customField setStringValue:@""];
  _selected = @"";
  [self.clearButton setHidden:YES];
  [self.window makeFirstResponder:self.customField];
  if (self.onType) self.onType(@"");
}

// Return in the search box picks the first match, or offers what was typed as a custom name.
- (BOOL)control:(NSControl *)control textView:(NSTextView *)textView doCommandBySelector:(SEL)selector {
  if (control == self.search && selector == @selector(insertNewline:)) {
    NSArray *matches = [self matches];
    if ([matches count] > 0) { _customMode = NO; [self choose:matches[0][@"name"]]; }
    else if ([self.query length] > 0) [self customClicked:nil];
    return YES;
  }
  return NO;
}

@end
