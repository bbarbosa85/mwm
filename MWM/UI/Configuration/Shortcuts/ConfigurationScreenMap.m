//
//  ConfigurationScreenMap.m
//
//  This program is free software: you can redistribute it and/or modify
//  it under the terms of the GNU General Public License as published by
//  the Free Software Foundation, either version 3 of the License, or
//  (at your option) any later version.
//

#import "ConfigurationScreenMap.h"
#import "MWMDisplays.h"
#import "MWMTheme.h"

static const CGFloat kMapHeight = 104;
static const CGFloat kChipHeight = 26;

typedef NS_ENUM(NSInteger, ScreenTileStyle) { ScreenTileScreen, ScreenTileChip, ScreenTileLink };

// One clickable thing: a screen on the desk, or a chip.
@interface ScreenTile : NSButton
@property (assign) ScreenTileStyle style;
@property (assign) BOOL chosen;
@property (copy) NSString *line1;
@property (copy, nullable) NSString *line2;
@property (copy, nullable) NSString *symbol;
@property (copy) NSString *value;
@end

@implementation ScreenTile
- (BOOL)isFlipped { return YES; }
- (void)drawRect:(NSRect)dirtyRect {
  NSRect bounds = NSInsetRect(self.bounds, 0.5, 0.5);
  NSColor *accent = [MWMTheme accent];
  if (self.style == ScreenTileLink) {
    NSDictionary *attrs = @{NSFontAttributeName: [MWMTheme fontSmall], NSForegroundColorAttributeName: accent};
    NSSize size = [self.line1 sizeWithAttributes:attrs];
    [self.line1 drawAtPoint:NSMakePoint(0, (NSHeight(self.bounds) - size.height) / 2) withAttributes:attrs];
    return;
  }
  BOOL pill = self.style == ScreenTileChip;
  NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:bounds xRadius:pill ? NSHeight(bounds) / 2 : 6 yRadius:pill ? NSHeight(bounds) / 2 : 6];
  [(self.chosen ? [MWMTheme tint:accent opacity:0.16] : [MWMTheme surface]) setFill];
  [path fill];
  [(self.chosen ? accent : [MWMTheme stroke]) setStroke];
  [path setLineWidth:self.chosen ? 1.5 : 1];
  [path stroke];
  NSColor *text = self.chosen ? accent : [MWMTheme textPrimary];
  NSDictionary *a1 = @{NSFontAttributeName: pill ? [MWMTheme fontSmall] : [MWMTheme fontCaptionStrong], NSForegroundColorAttributeName: text};
  NSDictionary *a2 = @{NSFontAttributeName: [MWMTheme fontCaption], NSForegroundColorAttributeName: [MWMTheme textSecondary]};
  if (pill) {
    CGFloat x = 12;
    if (self.symbol != nil) {
      NSImage *image = [NSImage imageWithSystemSymbolName:self.symbol accessibilityDescription:nil];
      NSImage *tinted = [image imageWithSymbolConfiguration:[NSImageSymbolConfiguration configurationWithPointSize:12 weight:NSFontWeightRegular]];
      NSRect r = NSMakeRect(x, (NSHeight(self.bounds) - 14) / 2, 14, 14);
      [tinted drawInRect:r fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1 respectFlipped:YES hints:nil];
      x += 20;
    }
    NSSize size = [self.line1 sizeWithAttributes:a1];
    [self.line1 drawAtPoint:NSMakePoint(x, (NSHeight(self.bounds) - size.height) / 2) withAttributes:a1];
    return;
  }
  NSSize s1 = [self.line1 sizeWithAttributes:a1], s2 = self.line2 ? [self.line2 sizeWithAttributes:a2] : NSZeroSize;
  CGFloat total = s1.height + (self.line2 ? s2.height : 0), y = (NSHeight(self.bounds) - total) / 2;
  NSMutableParagraphStyle *style = [[NSMutableParagraphStyle alloc] init];
  [style setAlignment:NSTextAlignmentCenter];
  [style setLineBreakMode:NSLineBreakByTruncatingTail];
  NSMutableDictionary *c1 = [a1 mutableCopy], *c2 = [a2 mutableCopy];
  c1[NSParagraphStyleAttributeName] = style; c2[NSParagraphStyleAttributeName] = style;
  [self.line1 drawInRect:NSMakeRect(4, y, NSWidth(self.bounds) - 8, s1.height) withAttributes:c1];
  if (self.line2) [self.line2 drawInRect:NSMakeRect(4, y + s1.height, NSWidth(self.bounds) - 8, s2.height) withAttributes:c2];
}
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }
@end

@interface ConfigurationScreenMap ()
@property (strong) NSMutableArray<ScreenTile *> *deskTiles;   // the screens on the desk, in the order of `screens`
@property (strong) NSMutableArray<NSDictionary *> *deskScreens;
@property (strong) NSView *desk;
@property (strong) NSStackView *chips;
@end

@implementation ConfigurationScreenMap

+ (instancetype)mapWithScreens:(NSArray<NSDictionary *> *)screens selected:(NSString *)selected {
  ConfigurationScreenMap *map = [[ConfigurationScreenMap alloc] initWithFrame:NSZeroRect];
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
    _desk = [[NSView alloc] init];
    [_desk setTranslatesAutoresizingMaskIntoConstraints:NO];
    _chips = [NSStackView stackViewWithViews:@[]];
    [_chips setSpacing:8];
    [_chips setOrientation:NSUserInterfaceLayoutOrientationHorizontal];
    [_chips setAlignment:NSLayoutAttributeCenterY];
    [_chips setTranslatesAutoresizingMaskIntoConstraints:NO];
    [self addSubview:_desk];
    [self addSubview:_chips];
    [NSLayoutConstraint activateConstraints:@[
      [_desk.topAnchor constraintEqualToAnchor:self.topAnchor],
      [_desk.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
      [_desk.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
      [_desk.heightAnchor constraintEqualToConstant:kMapHeight],
      [_chips.topAnchor constraintEqualToAnchor:_desk.bottomAnchor constant:10],
      [_chips.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
      [_chips.trailingAnchor constraintLessThanOrEqualToAnchor:self.trailingAnchor],
      [_chips.heightAnchor constraintEqualToConstant:kChipHeight],
      [_chips.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
      [self.widthAnchor constraintGreaterThanOrEqualToConstant:300],
    ]];
  }
  return self;
}

- (void)setScreens:(NSArray<NSDictionary *> *)screens { _screens = [screens copy]; [self rebuild]; }
- (void)setExtras:(NSArray<NSDictionary *> *)extras { _extras = [extras copy]; [self rebuild]; }
- (void)setShowsCurrent:(BOOL)shows { _showsCurrent = shows; [self rebuild]; }
- (void)setSelected:(NSString *)selected { _selected = [selected copy] ?: @""; [self rebuild]; }

- (ScreenTile *)tileWithStyle:(ScreenTileStyle)style line1:(NSString *)line1 line2:(NSString *)line2 value:(NSString *)value chosen:(BOOL)chosen {
  ScreenTile *tile = [[ScreenTile alloc] initWithFrame:NSZeroRect];
  [tile setBordered:NO];
  [tile setTitle:@""];
  [tile setTarget:self];
  [tile setAction:@selector(tileClicked:)];
  tile.value = value ?: @"";
  tile.style = style; tile.line1 = line1; tile.line2 = line2; tile.chosen = chosen;
  [tile setToolTip:line2 ? [NSString stringWithFormat:@"%@ · %@", line1, line2] : line1];
  [tile setAccessibilityLabel:line1];
  [tile setIdentifier:value != nil ? [@"screen-" stringByAppendingString:value.length ? value : @"current"] : nil];
  [tile setTranslatesAutoresizingMaskIntoConstraints:style != ScreenTileScreen];   // desk tiles are framed in layout
  return tile;
}

- (void)rebuild {
  if (self.desk == nil) return;
  for (NSView *view in [self.desk.subviews copy]) [view removeFromSuperview];
  for (NSView *view in [self.chips.arrangedSubviews copy]) { [self.chips removeArrangedSubview:view]; [view removeFromSuperview]; }
  self.deskTiles = [NSMutableArray array];
  self.deskScreens = [NSMutableArray array];
  BOOL known = [self.selected length] == 0 && self.showsCurrent;
  NSMutableArray *offDesk = [NSMutableArray array];
  for (NSDictionary *screen in self.screens) {
    NSString *value = screen[@"value"];
    if ([value isEqualToString:self.selected]) known = YES;
    MWMDisplay *display = screen[@"display"];
    if (display == nil) { [offDesk addObject:screen]; continue; }
    NSString *size = [display sizeText];
    ScreenTile *tile = [self tileWithStyle:ScreenTileScreen line1:screen[@"title"] line2:[screen[@"isNew"] boolValue] ? [size stringByAppendingString:@" · new"] : size value:value chosen:[value isEqualToString:self.selected]];
    [tile setTranslatesAutoresizingMaskIntoConstraints:YES];
    [self.desk addSubview:tile];
    [self.deskTiles addObject:tile];
    [self.deskScreens addObject:screen];
  }
  if (self.showsCurrent) {
    ScreenTile *current = [self tileWithStyle:ScreenTileChip line1:@"Current screen" line2:nil value:@"" chosen:[self.selected length] == 0];
    current.symbol = @"location";
    [current.widthAnchor constraintEqualToConstant:134].active = YES;
    [current.heightAnchor constraintEqualToConstant:kChipHeight].active = YES;
    [self.chips addArrangedSubview:current];
  } else if ([self.selected length] == 0) {
    known = NO;
  }
  for (NSDictionary *extra in self.extras) {
    if ([extra[@"value"] isEqualToString:self.selected]) known = YES;
    ScreenTile *chip = [self tileWithStyle:ScreenTileChip line1:extra[@"title"] line2:nil value:extra[@"value"] chosen:[extra[@"value"] isEqualToString:self.selected]];
    chip.symbol = extra[@"symbol"];
    NSSize size = [extra[@"title"] sizeWithAttributes:@{NSFontAttributeName: [MWMTheme fontSmall]}];
    [chip.widthAnchor constraintEqualToConstant:ceil(size.width) + (extra[@"symbol"] ? 46 : 26)].active = YES;
    [chip.heightAnchor constraintEqualToConstant:kChipHeight].active = YES;
    [self.chips addArrangedSubview:chip];
  }
  NSMutableArray *others = [offDesk mutableCopy];
  if (!known && [self.selected length] > 0) [others addObject:@{@"value": self.selected, @"title": self.selected, @"unknown": @YES}];
  for (NSDictionary *screen in others) {
    NSString *title = [screen[@"unknown"] boolValue] ? screen[@"title"] : screen[@"title"];
    NSString *line = [NSString stringWithFormat:@"%@ · not connected", title];
    ScreenTile *chip = [self tileWithStyle:ScreenTileChip line1:line line2:nil value:screen[@"value"] chosen:[screen[@"value"] isEqualToString:self.selected]];
    NSSize size = [line sizeWithAttributes:@{NSFontAttributeName: [MWMTheme fontSmall]}];
    [chip.widthAnchor constraintEqualToConstant:ceil(size.width) + 26].active = YES;
    [chip.heightAnchor constraintEqualToConstant:kChipHeight].active = YES;
    [self.chips addArrangedSubview:chip];
  }
  ScreenTile *manage = [self tileWithStyle:ScreenTileLink line1:@"Manage displays…" line2:nil value:nil chosen:NO];
  [manage setIdentifier:@"screen-manage"];
  [manage setAction:@selector(manageClicked:)];
  [manage.widthAnchor constraintEqualToConstant:112].active = YES;
  [manage.heightAnchor constraintEqualToConstant:kChipHeight].active = YES;
  [self.chips addArrangedSubview:manage];
  [self setNeedsLayout:YES];
}

- (void)layout {
  [super layout];
  [self layoutDesk];
}

// The displays at their places, scaled to fit the strip and centered in it.
- (void)layoutDesk {
  NSUInteger n = [self.deskTiles count];
  if (n == 0) return;
  CGFloat minX = CGFLOAT_MAX, minY = CGFLOAT_MAX, maxX = -CGFLOAT_MAX, maxY = -CGFLOAT_MAX;
  for (NSDictionary *screen in self.deskScreens) {
    MWMDisplay *d = screen[@"display"];
    minX = MIN(minX, d.originX); minY = MIN(minY, d.originY);
    maxX = MAX(maxX, d.originX + d.width); maxY = MAX(maxY, d.originY + d.height);
  }
  CGFloat spanX = MAX(maxX - minX, 1), spanY = MAX(maxY - minY, 1);
  CGFloat W = NSWidth(self.desk.bounds), H = NSHeight(self.desk.bounds);
  CGFloat scale = MIN(W / spanX, H / spanY);
  scale = MIN(scale, 0.12);    // one screen alone does not fill the whole strip
  CGFloat offsetX = (W - spanX * scale) / 2, offsetY = (H - spanY * scale) / 2;
  for (NSUInteger i = 0; i < n; i++) {
    MWMDisplay *d = self.deskScreens[i][@"display"];
    NSRect frame = NSMakeRect(offsetX + (d.originX - minX) * scale, offsetY + (d.originY - minY) * scale, d.width * scale, d.height * scale);
    [self.deskTiles[i] setFrame:NSIntegralRect(NSInsetRect(frame, 3, 3))];
  }
}

- (BOOL)isFlipped { return YES; }

- (void)tileClicked:(ScreenTile *)tile {
  if (self.onChoose) self.onChoose(tile.value);
}

- (void)manageClicked:(id)sender { if (self.onManage) self.onManage(); }

@end
