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

static const CGFloat kCardHeight = 50, kGap = 8, kMinCardWidth = 140, kMaxCardWidth = 230;

typedef NS_ENUM(NSInteger, ScreenTileStyle) { ScreenTileCard, ScreenTileLink };

// One card: a screen, Current screen, a Next or Previous choice, or the Manage displays link.
@interface ScreenTile : NSButton
@property (assign) ScreenTileStyle style;
@property (assign) BOOL chosen;
@property (copy) NSString *line1;
@property (copy, nullable) NSString *line2;
@property (copy, nullable) NSString *symbol;     // for a card without a screen of its own
@property (assign) CGSize shape;                 // a screen's proportions (width, height), zero when it has none
@property (assign) BOOL dim;                     // not connected
@property (copy) NSString *value;
@end

@implementation ScreenTile
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }

- (NSDictionary *)attributesFor:(NSFont *)font color:(NSColor *)color {
  return @{NSFontAttributeName: font, NSForegroundColorAttributeName: color};
}

- (CGFloat)wantedWidth {
  if (self.style == ScreenTileLink) return ceil([self.line1 sizeWithAttributes:[self attributesFor:[MWMTheme fontSmall] color:[MWMTheme accent]]].width) + 4;
  CGFloat text = MAX([self.line1 sizeWithAttributes:[self attributesFor:[MWMTheme fontBodyStrong] color:[MWMTheme textPrimary]]].width,
                     self.line2 ? [self.line2 sizeWithAttributes:[self attributesFor:[MWMTheme fontCaption] color:[MWMTheme textSecondary]]].width : 0);
  return MIN(kMaxCardWidth, MAX(kMinCardWidth, ceil(text) + 58 + 14));
}

- (void)drawRect:(NSRect)dirtyRect {
  NSColor *accent = [MWMTheme accent];
  if (self.style == ScreenTileLink) {
    NSDictionary *attrs = [self attributesFor:[MWMTheme fontSmall] color:accent];
    NSSize size = [self.line1 sizeWithAttributes:attrs];
    [self.line1 drawAtPoint:NSMakePoint(2, (NSHeight(self.bounds) - size.height) / 2) withAttributes:attrs];
    return;
  }
  NSRect bounds = NSInsetRect(self.bounds, 0.75, 0.75);
  NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:bounds xRadius:MWMRadiusM yRadius:MWMRadiusM];
  [(self.chosen ? [MWMTheme tint:accent opacity:0.14] : [MWMTheme surface]) setFill];
  [path fill];
  [(self.chosen ? accent : [MWMTheme stroke]) setStroke];
  [path setLineWidth:self.chosen ? 1.5 : 1];
  if (self.dim && !self.chosen) { CGFloat dash[] = {4, 3}; [path setLineDash:dash count:2 phase:0]; }
  [path stroke];
  NSColor *iconColor = self.chosen ? accent : [MWMTheme textSecondary];
  NSRect iconArea = NSMakeRect(12, 0, 34, NSHeight(self.bounds));
  if (self.shape.width > 0 && self.shape.height > 0) {
    CGFloat scale = MIN(32 / self.shape.width, 22 / self.shape.height);
    NSSize s = NSMakeSize(self.shape.width * scale, self.shape.height * scale);
    NSRect monitor = NSMakeRect(NSMidX(iconArea) - s.width / 2, NSMidY(iconArea) - s.height / 2, s.width, s.height);
    NSBezierPath *m = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(monitor, 0.75, 0.75) xRadius:2.5 yRadius:2.5];
    [m setLineWidth:1.5];
    [[iconColor colorWithAlphaComponent:self.chosen ? 0.25 : 0.12] setFill]; [m fill];
    [iconColor setStroke]; [m stroke];
  } else if (self.symbol != nil) {
    NSImage *image = [NSImage imageWithSystemSymbolName:self.symbol accessibilityDescription:nil];
    NSImageSymbolConfiguration *config = [[NSImageSymbolConfiguration configurationWithPointSize:16 weight:NSFontWeightRegular] configurationByApplyingConfiguration:[NSImageSymbolConfiguration configurationWithPaletteColors:@[iconColor]]];
    image = [image imageWithSymbolConfiguration:config];
    NSSize s = [image size];
    [image drawInRect:NSMakeRect(NSMidX(iconArea) - s.width / 2, NSMidY(iconArea) - s.height / 2, s.width, s.height) fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1 respectFlipped:YES hints:nil];
  }
  NSMutableParagraphStyle *style = [[NSMutableParagraphStyle alloc] init];
  [style setLineBreakMode:NSLineBreakByTruncatingTail];
  NSMutableDictionary *a1 = [[self attributesFor:[MWMTheme fontBodyStrong] color:self.chosen ? accent : [MWMTheme textPrimary]] mutableCopy];
  NSMutableDictionary *a2 = [[self attributesFor:[MWMTheme fontCaption] color:[MWMTheme textSecondary]] mutableCopy];
  a1[NSParagraphStyleAttributeName] = style; a2[NSParagraphStyleAttributeName] = style;
  CGFloat h1 = [self.line1 sizeWithAttributes:a1].height, h2 = self.line2 ? [self.line2 sizeWithAttributes:a2].height : 0;
  CGFloat y = (NSHeight(self.bounds) - h1 - h2) / 2, x = 58, w = NSWidth(self.bounds) - x - 10;
  [self.line1 drawInRect:NSMakeRect(x, y, w, h1) withAttributes:a1];
  if (self.line2) [self.line2 drawInRect:NSMakeRect(x, y + h1, w, h2) withAttributes:a2];
}
@end

@interface ConfigurationScreenMap ()
@property (strong) NSMutableArray<ScreenTile *> *tiles;
@property (assign) CGFloat contentHeight;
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
    _tiles = [NSMutableArray array];
    _contentHeight = kCardHeight;
    [[self.widthAnchor constraintGreaterThanOrEqualToConstant:300] setActive:YES];
  }
  return self;
}

- (BOOL)isFlipped { return YES; }
- (NSSize)intrinsicContentSize { return NSMakeSize(NSViewNoIntrinsicMetric, self.contentHeight); }

- (void)setScreens:(NSArray<NSDictionary *> *)screens { _screens = [screens copy]; [self rebuild]; }
- (void)setExtras:(NSArray<NSDictionary *> *)extras { _extras = [extras copy]; [self rebuild]; }
- (void)setShowsCurrent:(BOOL)shows { _showsCurrent = shows; [self rebuild]; }
- (void)setSelected:(NSString *)selected { _selected = [selected copy] ?: @""; [self rebuild]; }

- (ScreenTile *)tileWithStyle:(ScreenTileStyle)style line1:(NSString *)line1 line2:(NSString *)line2 value:(NSString *)value {
  ScreenTile *tile = [[ScreenTile alloc] initWithFrame:NSZeroRect];
  [tile setBordered:NO];
  [tile setTitle:@""];
  [tile setTarget:self];
  [tile setAction:@selector(tileClicked:)];
  tile.style = style; tile.line1 = line1; tile.line2 = line2; tile.value = value ?: @"";
  tile.chosen = value != nil && [value isEqualToString:self.selected] && style == ScreenTileCard;
  [tile setToolTip:line2 ? [NSString stringWithFormat:@"%@ · %@", line1, line2] : line1];
  [tile setAccessibilityLabel:line1];
  [tile setIdentifier:value != nil ? [@"screen-" stringByAppendingString:value.length ? value : @"current"] : nil];
  [tile setTranslatesAutoresizingMaskIntoConstraints:YES];
  return tile;
}

- (void)rebuild {
  if (self.tiles == nil) return;
  for (ScreenTile *tile in self.tiles) [tile removeFromSuperview];
  [self.tiles removeAllObjects];
  BOOL known = [self.selected length] == 0 && self.showsCurrent;
  for (NSDictionary *screen in self.screens) {
    NSString *value = screen[@"value"];
    if ([value isEqualToString:self.selected]) known = YES;
    MWMDisplay *display = screen[@"display"];
    NSString *line2 = display != nil ? ([screen[@"isNew"] boolValue] ? [[display sizeText] stringByAppendingString:@" · new"] : [display sizeText]) : @"not connected";
    ScreenTile *tile = [self tileWithStyle:ScreenTileCard line1:screen[@"title"] line2:line2 value:value];
    if (display != nil) tile.shape = CGSizeMake(display.width, display.height);
    else { tile.symbol = @"display"; tile.dim = YES; }
    [self.tiles addObject:tile];
  }
  if (self.showsCurrent) {
    ScreenTile *current = [self tileWithStyle:ScreenTileCard line1:@"Current screen" line2:@"the one you are on" value:@""];
    current.symbol = @"location";
    [self.tiles addObject:current];
  }
  for (NSDictionary *extra in self.extras) {
    if ([extra[@"value"] isEqualToString:self.selected]) known = YES;
    ScreenTile *card = [self tileWithStyle:ScreenTileCard line1:extra[@"title"] line2:extra[@"subtitle"] value:extra[@"value"]];
    card.symbol = extra[@"symbol"];
    [self.tiles addObject:card];
  }
  if (!known && [self.selected length] > 0) {   // a value the list doesn't know: keep it, so it isn't lost
    ScreenTile *other = [self tileWithStyle:ScreenTileCard line1:self.selected line2:@"not connected" value:self.selected];
    other.symbol = @"display"; other.dim = YES;
    [self.tiles insertObject:other atIndex:[self.screens count]];
  }
  ScreenTile *manage = [self tileWithStyle:ScreenTileLink line1:@"Manage displays…" line2:nil value:nil];
  [manage setIdentifier:@"screen-manage"];
  [manage setAction:@selector(manageClicked:)];
  [self.tiles addObject:manage];
  for (ScreenTile *tile in self.tiles) [self addSubview:tile];
  [self setNeedsLayout:YES];
}

// The cards left to right, onto another line when they don't fit.
- (void)layout {
  [super layout];
  CGFloat width = NSWidth(self.bounds), x = 0, y = 0;
  for (ScreenTile *tile in self.tiles) {
    CGFloat w = [tile wantedWidth];
    if (x > 0 && x + w > width) { x = 0; y += kCardHeight + kGap; }
    [tile setFrame:NSMakeRect(x, y, w, kCardHeight)];
    x += w + kGap;
  }
  CGFloat height = y + kCardHeight;
  if (fabs(height - self.contentHeight) > 0.5) {
    self.contentHeight = height;
    [self invalidateIntrinsicContentSize];
  }
}

- (void)tileClicked:(ScreenTile *)tile { if (self.onChoose) self.onChoose(tile.value); }
- (void)manageClicked:(id)sender { if (self.onManage) self.onManage(); }

@end
