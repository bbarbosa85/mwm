//
//  ConfigurationScreenList.m
//
//  This program is free software: you can redistribute it and/or modify
//  it under the terms of the GNU General Public License as published by
//  the Free Software Foundation, either version 3 of the License, or
//  (at your option) any later version.
//

#import "ConfigurationScreenList.h"
#import "MWMDisplays.h"
#import "ConfigurationListParts.h"
#import "MWMTheme.h"

static const CGFloat kRowHeight = 38, kLinkHeight = 28;

typedef NS_ENUM(NSInteger, ScreenRowStyle) { ScreenRowChoice, ScreenRowLink };

// One row of the list: a radio button, an icon, a name, and a note at the right. Or the Manage displays link.
@interface ScreenRow : NSButton
@property (assign) ScreenRowStyle style;
@property (assign) BOOL chosen;
@property (assign) BOOL last;
@property (copy) NSString *line1;
@property (copy, nullable) NSString *line2;
@property (copy, nullable) NSString *symbol;
@property (copy) NSString *value;
@end

@implementation ScreenRow
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }

- (void)drawRect:(NSRect)dirtyRect {
  NSColor *accent = [MWMTheme accent];
  NSRect bounds = self.bounds;
  if (self.style == ScreenRowLink) {
    NSDictionary *attrs = @{NSFontAttributeName: [MWMTheme fontSmall], NSForegroundColorAttributeName: accent};
    NSSize size = [self.line1 sizeWithAttributes:attrs];
    [self.line1 drawAtPoint:NSMakePoint(2, (NSHeight(bounds) - size.height) / 2) withAttributes:attrs];
    return;
  }
  ConfigurationDrawRadioRow(bounds, self.chosen, self.last);
  // The icon.
  NSColor *iconColor = self.chosen ? accent : [MWMTheme textSecondary];
  if (self.symbol != nil) {
    NSImage *image = [NSImage imageWithSystemSymbolName:self.symbol accessibilityDescription:nil];
    NSImageSymbolConfiguration *config = [[NSImageSymbolConfiguration configurationWithPointSize:14 weight:NSFontWeightRegular] configurationByApplyingConfiguration:[NSImageSymbolConfiguration configurationWithPaletteColors:@[iconColor]]];
    image = [image imageWithSymbolConfiguration:config];
    NSSize s = [image size];
    [image drawInRect:NSMakeRect(44 + (20 - s.width) / 2, (NSHeight(bounds) - s.height) / 2, s.width, s.height) fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1 respectFlipped:YES hints:nil];
  }
  // The name, and the note right-aligned.
  NSMutableParagraphStyle *left = [[NSMutableParagraphStyle alloc] init], *right = [[NSMutableParagraphStyle alloc] init];
  [left setLineBreakMode:NSLineBreakByTruncatingTail];
  [right setLineBreakMode:NSLineBreakByTruncatingTail]; [right setAlignment:NSTextAlignmentRight];
  NSDictionary *a1 = @{NSFontAttributeName: self.chosen ? [MWMTheme fontBodyStrong] : [MWMTheme fontBody], NSForegroundColorAttributeName: self.chosen ? accent : [MWMTheme textPrimary], NSParagraphStyleAttributeName: left};
  NSDictionary *a2 = @{NSFontAttributeName: [MWMTheme fontSmall], NSForegroundColorAttributeName: [MWMTheme textSecondary], NSParagraphStyleAttributeName: right};
  CGFloat noteWidth = self.line2 ? MIN(260, ceil([self.line2 sizeWithAttributes:a2].width) + 2) : 0;
  CGFloat h1 = [self.line1 sizeWithAttributes:a1].height;
  [self.line1 drawInRect:NSMakeRect(76, (NSHeight(bounds) - h1) / 2, NSWidth(bounds) - 76 - noteWidth - 28, h1) withAttributes:a1];
  if (self.line2) {
    CGFloat h2 = [self.line2 sizeWithAttributes:a2].height;
    [self.line2 drawInRect:NSMakeRect(NSWidth(bounds) - noteWidth - 14, (NSHeight(bounds) - h2) / 2, noteWidth, h2) withAttributes:a2];
  }
}
@end

@interface ConfigurationScreenList ()
@property (strong) NSMutableArray<ScreenRow *> *rows;
@property (strong) ConfigurationListCard *card;
@property (strong) ScreenRow *link;
@end

@implementation ConfigurationScreenList

+ (instancetype)listWithScreens:(NSArray<NSDictionary *> *)screens selected:(NSString *)selected {
  ConfigurationScreenList *map = [[ConfigurationScreenList alloc] initWithFrame:NSZeroRect];
  map.screens = screens;
  map.selected = selected;
  return map;
}

- (instancetype)initWithFrame:(NSRect)frame {
  if ((self = [super initWithFrame:frame])) {
    [self setTranslatesAutoresizingMaskIntoConstraints:NO];
    [self setIdentifier:@"screen-map"];
    _screens = @[];
    _selected = @"";
    _extras = @[];
    _showsCurrent = YES;
    _rows = [NSMutableArray array];
    _card = [[ConfigurationListCard alloc] init];
    [self addSubview:_card];
    [[self.widthAnchor constraintGreaterThanOrEqualToConstant:300] setActive:YES];
  }
  return self;
}

- (BOOL)isFlipped { return YES; }
- (BOOL)wantsUpdateLayer { return NO; }
- (void)viewDidChangeEffectiveAppearance {
  [super viewDidChangeEffectiveAppearance];
}

- (NSSize)intrinsicContentSize {
  return NSMakeSize(NSViewNoIntrinsicMetric, [self.rows count] * kRowHeight + 6 + kLinkHeight);
}

- (void)setScreens:(NSArray<NSDictionary *> *)screens { _screens = [screens copy]; [self rebuild]; }
- (void)setExtras:(NSArray<NSDictionary *> *)extras { _extras = [extras copy]; [self rebuild]; }
- (void)setShowsCurrent:(BOOL)shows { _showsCurrent = shows; [self rebuild]; }
- (void)setSelected:(NSString *)selected { _selected = [selected copy] ?: @""; [self rebuild]; }

- (ScreenRow *)rowWithTitle:(NSString *)title note:(NSString *)note symbol:(NSString *)symbol value:(NSString *)value {
  ScreenRow *row = [[ScreenRow alloc] initWithFrame:NSZeroRect];
  [row setBordered:NO];
  [row setTitle:@""];
  [row setTarget:self];
  [row setAction:@selector(rowClicked:)];
  row.style = ScreenRowChoice; row.line1 = title; row.line2 = note; row.symbol = symbol; row.value = value;
  row.chosen = [value isEqualToString:self.selected];
  [row setToolTip:note ? [NSString stringWithFormat:@"%@ · %@", title, note] : title];
  [row setAccessibilityLabel:title];
  [row setIdentifier:[@"screen-" stringByAppendingString:value.length ? value : @"current"]];
  [row setTranslatesAutoresizingMaskIntoConstraints:YES];
  return row;
}

// Where a screen sits among the others, in a word: left, middle, right, above, below.
- (NSString *)placeOfDisplay:(MWMDisplay *)display among:(NSArray<MWMDisplay *> *)displays {
  if ([displays count] < 2) return nil;
  CGFloat minX = CGFLOAT_MAX, maxX = -CGFLOAT_MAX, minY = CGFLOAT_MAX, maxY = -CGFLOAT_MAX;
  for (MWMDisplay *d in displays) { minX = MIN(minX, d.originX); maxX = MAX(maxX, d.originX); minY = MIN(minY, d.originY); maxY = MAX(maxY, d.originY); }
  if (maxX > minX) {
    if (display.originX == minX) return @"left";
    if (display.originX == maxX) return @"right";
    return @"middle";
  }
  if (display.originY == minY) return @"top";
  if (display.originY == maxY) return @"bottom";
  return @"middle";
}

- (void)rebuild {
  if (self.rows == nil) return;
  for (ScreenRow *row in self.rows) [row removeFromSuperview];
  [self.rows removeAllObjects];
  [self.link removeFromSuperview];
  BOOL known = [self.selected length] == 0 && self.showsCurrent;
  NSMutableArray<MWMDisplay *> *shown = [NSMutableArray array];
  for (NSDictionary *screen in self.screens) if (screen[@"display"] != nil) [shown addObject:screen[@"display"]];
  for (NSDictionary *screen in self.screens) {
    NSString *value = screen[@"value"];
    if ([value isEqualToString:self.selected]) known = YES;
    MWMDisplay *display = screen[@"display"];
    NSString *note;
    if (display == nil) {
      note = @"not connected";
    } else {
      NSString *place = [self placeOfDisplay:display among:shown];
      note = [NSString stringWithFormat:@"%@%@%@", [display sizeText], place ? [@" · " stringByAppendingString:place] : @"", [screen[@"isNew"] boolValue] ? @" · new" : @""];
    }
    [self.rows addObject:[self rowWithTitle:screen[@"title"] note:note symbol:display == nil ? @"display.trianglebadge.exclamationmark" : (display.builtIn ? @"laptopcomputer" : @"display") value:value]];
  }
  for (NSDictionary *extra in self.extras) if ([extra[@"value"] isEqualToString:self.selected]) known = YES;
  if (!known && [self.selected length] > 0) {   // a value the list doesn't know: keep it, so it isn't lost
    [self.rows addObject:[self rowWithTitle:self.selected note:@"not connected" symbol:@"display.trianglebadge.exclamationmark" value:self.selected]];
  }
  if (self.showsCurrent) [self.rows addObject:[self rowWithTitle:@"Current screen" note:@"the one you are on" symbol:@"location" value:@""]];
  for (NSDictionary *extra in self.extras) {
    [self.rows addObject:[self rowWithTitle:extra[@"title"] note:extra[@"subtitle"] symbol:extra[@"symbol"] value:extra[@"value"]]];
  }
  [[self.rows lastObject] setLast:YES];
  for (ScreenRow *row in self.rows) [self.card addSubview:row];
  self.link = [[ScreenRow alloc] initWithFrame:NSZeroRect];
  [self.link setBordered:NO];
  [self.link setTitle:@""];
  [self.link setTarget:self];
  [self.link setAction:@selector(manageClicked:)];
  self.link.style = ScreenRowLink; self.link.line1 = @"Manage displays…";
  [self.link setIdentifier:@"screen-manage"];
  [self.link setAccessibilityLabel:@"Manage displays"];
  [self.link setTranslatesAutoresizingMaskIntoConstraints:YES];
  [self addSubview:self.link];
  [self invalidateIntrinsicContentSize];
  [self setNeedsLayout:YES];
}

- (void)layout {
  [super layout];
  CGFloat width = NSWidth(self.bounds), height = [self.rows count] * kRowHeight;
  [self.card setFrame:NSMakeRect(0, 0, width, height)];
  CGFloat y = 0;
  for (ScreenRow *row in self.rows) { [row setFrame:NSMakeRect(0, y, width, kRowHeight)]; y += kRowHeight; }
  [self.link setFrame:NSMakeRect(0, height + 6, 130, kLinkHeight)];
}

- (void)rowClicked:(ScreenRow *)row { if (self.onChoose) self.onChoose(row.value); }
- (void)manageClicked:(id)sender { if (self.onManage) self.onManage(); }

@end
