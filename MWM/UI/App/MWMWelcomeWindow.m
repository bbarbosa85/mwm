//
//  MWMWelcomeWindow.m
//
//  This program is free software: you can redistribute it and/or modify
//  it under the terms of the GNU General Public License as published by
//  the Free Software Foundation, either version 3 of the License, or
//  (at your option) any later version.
//

#import "MWMWelcomeWindow.h"
#import "MWMComponents.h"
#import "MWMDisplays.h"
#import "MWMProfiles.h"
#import "MWMLogger.h"
#import "MWMConfigDocument.h"
#import "MWMLegacyMigration.h"
#import "MWMTheme.h"

static NSString *const kWelcomeShownKey = @"MWMWelcomeShown";
static const CGFloat kWelcomeWidth = 800, kRailWidth = 210, kPictureHeight = 210, kWelcomeHeight = 460;

#pragma mark - The steps

static const NSInteger kWelcomeStepCount = 5;

static NSArray<NSDictionary *> *WelcomeSteps(void) {
  NSUInteger screens = MAX([[MWMDisplays connected] count], (NSUInteger)1);
  return @[
    @{@"rail": @"Welcome", @"symbol": @"sparkles", @"title": @"Windows, from the keyboard",
      @"body": @"MWM moves and resizes windows, throws them between screens and brings apps forward, all with shortcuts you choose. This short tour covers your screens, the shortcuts you start with and your first profile. Skip it any time.",
      @"chip": @"About a minute"},
    @{@"rail": @"Your screens", @"symbol": @"display.2", @"title": @"MWM knows your screens",
      @"body": [NSString stringWithFormat:@"It found %lu display%@ and gives each one a name your shortcuts can use. Plugged in another one? Detect the screens again. Names can be changed later on the Displays page.", (unsigned long)screens, screens == 1 ? @"" : @"s"],
      @"chip": [NSString stringWithFormat:@"%lu screen%@ found", (unsigned long)screens, screens == 1 ? @"" : @"s"]},
    @{@"rail": @"Shortcuts to start", @"symbol": @"keyboard", @"title": @"Shortcuts that work right away",
      @"body": @"A set of shortcuts is ready: throw a window to another screen, push it to an edge, focus a neighbor or open an app. You can change every one of them.",
      @"chip": @"Settings, then Bindings"},
    @{@"rail": @"Make your own", @"symbol": @"plus.rectangle.on.rectangle", @"title": @"Build a shortcut in a few clicks",
      @"body": @"Pick the keys, then choose what they do: bring an app forward, move a window to a slot, throw it to another screen or push it to an edge.",
      @"chip": @"Bindings, then New Shortcut"},
    @{@"rail": @"Profiles", @"symbol": @"person.2", @"title": @"One setup for each desk",
      @"body": @"A profile holds your shortcuts, slots and screen names. Name your first one now; add a profile for the laptop later and activate either from the menu bar.",
      @"chip": @"Menu bar, then Profiles"},
  ];
}

#pragma mark - Drawing

static void DrawKeyCap(NSString *text, NSPoint origin, CGFloat *width) {
  NSDictionary *attrs = @{NSFontAttributeName: [MWMTheme fontSmall], NSForegroundColorAttributeName: [MWMTheme textPrimary]};
  NSSize size = [text sizeWithAttributes:attrs];
  CGFloat w = MAX(24, size.width + 14), h = 24;
  NSRect r = NSMakeRect(origin.x, origin.y, w, h);
  NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(r, 0.5, 0.5) xRadius:MWMRadiusS yRadius:MWMRadiusS];
  [[MWMTheme surface] setFill]; [p fill];
  [[MWMTheme stroke] setStroke]; [p stroke];
  [text drawAtPoint:NSMakePoint(NSMinX(r) + (w - size.width) / 2, NSMinY(r) + (h - size.height) / 2) withAttributes:attrs];
  *width = w;
}

static void DrawSymbol(NSString *name, NSRect rect, NSColor *color, CGFloat points) {
  NSImage *image = [NSImage imageWithSystemSymbolName:name accessibilityDescription:nil];
  if (image == nil) return;
  NSImageSymbolConfiguration *config = [NSImageSymbolConfiguration configurationWithPointSize:points weight:NSFontWeightRegular];
  image = [image imageWithSymbolConfiguration:[config configurationByApplyingConfiguration:[NSImageSymbolConfiguration configurationWithPaletteColors:@[color]]]];
  NSSize s = [image size];
  [image drawInRect:NSMakeRect(NSMidX(rect) - s.width / 2, NSMidY(rect) - s.height / 2, s.width, s.height) fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1 respectFlipped:YES hints:nil];
}

static void DrawText(NSString *text, NSRect rect, NSFont *font, NSColor *color, NSTextAlignment alignment) {
  NSMutableParagraphStyle *style = [[NSMutableParagraphStyle alloc] init];
  [style setAlignment:alignment];
  [style setLineBreakMode:NSLineBreakByTruncatingTail];
  NSDictionary *attrs = @{NSFontAttributeName: font, NSForegroundColorAttributeName: color, NSParagraphStyleAttributeName: style};
  NSSize size = [text sizeWithAttributes:attrs];
  [text drawInRect:NSMakeRect(rect.origin.x, NSMidY(rect) - size.height / 2, NSWidth(rect), size.height) withAttributes:attrs];
}

static void FillRounded(NSRect rect, CGFloat radius, NSColor *fill, NSColor *stroke, CGFloat line) {
  NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(rect, line / 2, line / 2) xRadius:radius yRadius:radius];
  if (fill) { [fill setFill]; [p fill]; }
  if (stroke) { [stroke setStroke]; [p setLineWidth:line]; [p stroke]; }
}

@interface MWMWelcomePicture : NSView
@property (assign, nonatomic) NSInteger step;
@property (copy, nonatomic) NSString *profileName;
@end

@implementation MWMWelcomePicture

- (BOOL)isFlipped { return YES; }
- (void)setStep:(NSInteger)step { _step = step; [self setNeedsDisplay:YES]; }
- (void)setProfileName:(NSString *)name { _profileName = [name copy]; [self setNeedsDisplay:YES]; }

- (void)drawRect:(NSRect)dirtyRect {
  NSRect bounds = self.bounds;
  FillRounded(bounds, MWMRadiusL, [MWMTheme surfaceStrong], nil, 0);
  switch (self.step) {
    case 0: [self drawPossibilitiesIn:bounds]; break;
    case 1: [self drawScreensIn:bounds]; break;
    case 2: [self drawDefaultsIn:bounds]; break;
    case 3: [self drawActionsIn:bounds]; break;
    default: [self drawProfilesIn:bounds]; break;
  }
}

// What MWM does, as four small tiles.
- (void)drawPossibilitiesIn:(NSRect)bounds {
  NSArray *tiles = @[@{@"s": @"rectangle.split.3x1", @"t": @"Move and resize"}, @{@"s": @"display.2", @"t": @"Throw to screens"},
                     @{@"s": @"macwindow", @"t": @"Focus apps"}, @{@"s": @"person.2", @"t": @"A profile per desk"}];
  CGFloat gap = 14, w = (NSWidth(bounds) - 72 - 3 * gap) / 4, h = 104, top = (NSHeight(bounds) - h) / 2 - 12;
  for (NSUInteger i = 0; i < [tiles count]; i++) {
    NSRect r = NSMakeRect(36 + i * (w + gap), top, w, h);
    FillRounded(r, MWMRadiusL, [MWMTheme surface], [MWMTheme stroke], 1);
    NSRect icon = NSMakeRect(NSMidX(r) - 20, NSMinY(r) + 16, 40, 40);
    FillRounded(icon, 10, [MWMTheme tint:[MWMTheme accent] opacity:0.16], nil, 0);
    DrawSymbol(tiles[i][@"s"], icon, [MWMTheme accent], 19);
    DrawText(tiles[i][@"t"], NSMakeRect(NSMinX(r) + 4, NSMinY(r) + 66, w - 8, 20), [MWMTheme fontSmall], [MWMTheme textPrimary], NSTextAlignmentCenter);
  }
  DrawText(@"Every one of them from a keyboard shortcut", NSMakeRect(0, NSHeight(bounds) - 42, NSWidth(bounds), 18), [MWMTheme fontSmall], [MWMTheme textSecondary], NSTextAlignmentCenter);
}

// The user's own displays, where they sit on the desk (two samples when none can be read).
- (void)drawScreensIn:(NSRect)bounds {
  NSArray<MWMDisplay *> *displays = [MWMDisplays connected];
  if ([displays count] == 0) displays = @[[MWMDisplay displayNamed:@"Studio Display" width:2560 height:1440 builtIn:NO x:0 y:0], [MWMDisplay displayNamed:@"Built-in" width:1512 height:982 builtIn:YES x:2560 y:458]];
  CGFloat minX = CGFLOAT_MAX, minY = CGFLOAT_MAX, maxX = -CGFLOAT_MAX, maxY = -CGFLOAT_MAX;
  for (MWMDisplay *d in displays) {
    minX = MIN(minX, d.originX); minY = MIN(minY, d.originY);
    maxX = MAX(maxX, d.originX + d.width); maxY = MAX(maxY, d.originY + d.height);
  }
  NSRect area = NSInsetRect(bounds, 36, 34);
  CGFloat scale = MIN(NSWidth(area) / MAX(maxX - minX, 1), (NSHeight(area) - 20) / MAX(maxY - minY, 1));
  scale = MIN(scale, 0.12);
  CGFloat ox = NSMidX(area) - (maxX - minX) * scale / 2, oy = NSMidY(area) - (maxY - minY) * scale / 2 - 8;
  NSUInteger i = 0;
  for (MWMDisplay *d in displays) {
    NSRect r = NSMakeRect(ox + (d.originX - minX) * scale, oy + (d.originY - minY) * scale, d.width * scale, d.height * scale);
    r = NSInsetRect(r, 3, 3);
    BOOL first = i++ == 0;
    FillRounded(r, 5, first ? [MWMTheme tint:[MWMTheme accent] opacity:0.16] : [MWMTheme surface], first ? [MWMTheme accent] : [MWMTheme stroke], first ? 1.5 : 1);
    DrawText([MWMDisplays suggestedNameForDisplay:d in:displays], NSMakeRect(NSMinX(r) + 6, NSMidY(r) - 16, NSWidth(r) - 12, 16), [MWMTheme fontBodyStrong], first ? [MWMTheme accent] : [MWMTheme textPrimary], NSTextAlignmentCenter);
    DrawText([d sizeText], NSMakeRect(NSMinX(r) + 6, NSMidY(r), NSWidth(r) - 12, 14), [MWMTheme fontCaption], [MWMTheme textSecondary], NSTextAlignmentCenter);
  }
  DrawText(@"Each screen gets a name your shortcuts can use", NSMakeRect(0, NSHeight(bounds) - 34, NSWidth(bounds), 18), [MWMTheme fontSmall], [MWMTheme textSecondary], NSTextAlignmentCenter);
}

// Three of the shortcuts a new profile starts with, each as its keys and what it does.
- (void)drawDefaultsIn:(NSRect)bounds {
  NSArray *rows = @[
    @{@"keys": @[@"⌃", @"⌥", @"1"], @"does": @"Throw the window to screen 1", @"symbol": @"display.2"},
    @{@"keys": @[@"⌃", @"⌘", @"→"], @"does": @"Push it to the right edge, a third wide", @"symbol": @"arrow.right.to.line"},
    @{@"keys": @[@"⌥", @"⇧", @"F"], @"does": @"Bring Finder to the front", @"symbol": @"macwindow"},
  ];
  CGFloat y = 30, rowHeight = 50;
  for (NSDictionary *row in rows) {
    NSRect card = NSMakeRect(36, y, NSWidth(bounds) - 72, 42);
    FillRounded(card, MWMRadiusM, [MWMTheme surface], [MWMTheme stroke], 1);
    CGFloat x = NSMinX(card) + 14, w;
    for (NSString *key in row[@"keys"]) { DrawKeyCap(key, NSMakePoint(x, NSMinY(card) + 9), &w); x += w + 5; }
    DrawSymbol(row[@"symbol"], NSMakeRect(NSMinX(card) + 150, NSMinY(card), 22, 42), [MWMTheme accent], 15);
    DrawText(row[@"does"], NSMakeRect(NSMinX(card) + 184, NSMinY(card), NSWidth(card) - 196, 42), [MWMTheme fontBody], [MWMTheme textPrimary], NSTextAlignmentLeft);
    y += rowHeight;
  }
}

// The four actions a shortcut can start with.
- (void)drawActionsIn:(NSRect)bounds {
  NSArray *cards = @[@{@"s": @"macwindow", @"t": @"Focus app", @"d": @"Bring an app forward"},
                     @{@"s": @"rectangle.split.3x1", @"t": @"Move to slot", @"d": @"Put it in an area"},
                     @{@"s": @"display.2", @"t": @"Throw to screen", @"d": @"Send it to a display"},
                     @{@"s": @"arrow.right.to.line", @"t": @"Push", @"d": @"Stick it to an edge"}];
  CGFloat gap = 12, w = (NSWidth(bounds) - 72 - gap) / 2, h = 70;
  for (NSUInteger i = 0; i < [cards count]; i++) {
    NSDictionary *c = cards[i];
    NSRect r = NSMakeRect(36 + (i % 2) * (w + gap), 30 + (i / 2) * (h + gap), w, h);
    FillRounded(r, MWMRadiusM, [MWMTheme surface], [MWMTheme stroke], 1);
    FillRounded(NSMakeRect(NSMinX(r) + 12, NSMinY(r) + 17, 36, 36), 9, [MWMTheme tint:[MWMTheme accent] opacity:0.16], nil, 0);
    DrawSymbol(c[@"s"], NSMakeRect(NSMinX(r) + 12, NSMinY(r) + 17, 36, 36), [MWMTheme accent], 17);
    DrawText(c[@"t"], NSMakeRect(NSMinX(r) + 58, NSMinY(r) + 14, w - 66, 20), [MWMTheme fontBodyStrong], [MWMTheme textPrimary], NSTextAlignmentLeft);
    DrawText(c[@"d"], NSMakeRect(NSMinX(r) + 58, NSMinY(r) + 36, w - 66, 18), [MWMTheme fontSmall], [MWMTheme textSecondary], NSTextAlignmentLeft);
  }
}

// Two profiles as they look on the Profiles page.
- (void)drawProfilesIn:(NSRect)bounds {
  NSArray *profiles = @[@{@"n": [self.profileName length] ? self.profileName : @"default", @"f": [NSString stringWithFormat:@"%@.mwm.yaml", [self.profileName length] ? self.profileName : @"default"], @"on": @YES}, @{@"n": @"Laptop only", @"f": @"Laptop only.mwm.yaml", @"on": @NO}];
  for (NSUInteger i = 0; i < [profiles count]; i++) {
    NSDictionary *p = profiles[i];
    NSRect card = NSMakeRect(60, 34 + i * 80, NSWidth(bounds) - 120, 68);
    FillRounded(card, MWMRadiusL, [MWMTheme surface], [MWMTheme stroke], 1);
    DrawText(p[@"n"], NSMakeRect(NSMinX(card) + 16, NSMinY(card) + 12, 250, 20), [MWMTheme fontBodyStrong], [MWMTheme textPrimary], NSTextAlignmentLeft);
    DrawText(p[@"f"], NSMakeRect(NSMinX(card) + 16, NSMinY(card) + 36, 250, 18), [MWMTheme fontSmall], [MWMTheme textSecondary], NSTextAlignmentLeft);
    if ([p[@"on"] boolValue]) {
      NSRect chip = NSMakeRect(NSMaxX(card) - 100, NSMinY(card) + 20, 80, 26);
      FillRounded(chip, 13, [MWMTheme tint:[MWMTheme success] opacity:0.18], nil, 0);
      DrawText(@"● Active", chip, [MWMTheme fontSmall], [MWMTheme success], NSTextAlignmentCenter);
    } else {
      NSRect button = NSMakeRect(NSMaxX(card) - 112, NSMinY(card) + 18, 92, 30);
      FillRounded(button, 7, [MWMTheme accent], nil, 0);
      DrawText(@"Activate", button, [MWMTheme fontBodyStrong], [NSColor whiteColor], NSTextAlignmentCenter);
    }
  }
}

@end

#pragma mark - The view

@interface MWMWelcomeView () <NSTextFieldDelegate>
@property (strong) MWMWelcomePicture *picture;
@property (strong) NSTextField *titleLabel, *bodyLabel;
@property (strong) MWMChipView *chip;
@property (strong) NSStackView *rail;
@property (strong) NSButton *backButton, *nextButton, *skipButton, *detectButton;
@property (strong) MWMNameField *nameField;
@property (strong) NSTextField *nameNote;
@property (strong) NSStackView *chipRow, *nameRow;
@end

@implementation MWMWelcomeView

+ (instancetype)welcomeView {
  MWMWelcomeView *view = [[MWMWelcomeView alloc] initWithFrame:NSMakeRect(0, 0, kWelcomeWidth, kWelcomeHeight)];
  [view build];
  return view;
}

- (BOOL)isFlipped { return YES; }

- (NSView *)railRowForStep:(NSInteger)index step:(NSDictionary *)step selected:(BOOL)selected {
  NSView *row = [[NSView alloc] init];
  [row setTranslatesAutoresizingMaskIntoConstraints:NO];
  [row setWantsLayer:YES];
  [row.layer setCornerRadius:MWMRadiusM];
  [row.layer setBackgroundColor:(selected ? [[MWMTheme tint:[MWMTheme accent] opacity:0.16] CGColor] : [[NSColor clearColor] CGColor])];
  NSColor *color = selected ? [MWMTheme accent] : [MWMTheme textSecondary];
  NSImageView *icon = [NSImageView imageViewWithImage:[NSImage imageWithSystemSymbolName:step[@"symbol"] accessibilityDescription:nil]];
  [icon setContentTintColor:color];
  [icon setSymbolConfiguration:[NSImageSymbolConfiguration configurationWithPointSize:15 weight:NSFontWeightRegular]];
  [icon setTranslatesAutoresizingMaskIntoConstraints:NO];
  NSTextField *label = [MWMComponents labelWithText:step[@"rail"] font:selected ? [MWMTheme fontBodyStrong] : [MWMTheme fontBody] color:selected ? [MWMTheme accent] : [MWMTheme textPrimary]];
  [label setTranslatesAutoresizingMaskIntoConstraints:NO];
  [row addSubview:icon]; [row addSubview:label];
  NSButton *hit = [NSButton buttonWithTitle:@"" target:self action:@selector(railClicked:)];
  [hit setBordered:NO]; [hit setTag:index]; [hit setTransparent:YES];
  [hit setIdentifier:[NSString stringWithFormat:@"welcome-step-%ld", (long)index]];
  [hit setAccessibilityLabel:step[@"rail"]];
  [hit setTranslatesAutoresizingMaskIntoConstraints:NO];
  [row addSubview:hit];
  [NSLayoutConstraint activateConstraints:@[
    [row.heightAnchor constraintEqualToConstant:40],
    [icon.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:12], [icon.centerYAnchor constraintEqualToAnchor:row.centerYAnchor], [icon.widthAnchor constraintEqualToConstant:22],
    [label.leadingAnchor constraintEqualToAnchor:icon.trailingAnchor constant:8], [label.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
    [hit.leadingAnchor constraintEqualToAnchor:row.leadingAnchor], [hit.trailingAnchor constraintEqualToAnchor:row.trailingAnchor],
    [hit.topAnchor constraintEqualToAnchor:row.topAnchor], [hit.bottomAnchor constraintEqualToAnchor:row.bottomAnchor],
  ]];
  return row;
}

- (void)build {
  [self setTranslatesAutoresizingMaskIntoConstraints:NO];
  NSView *side = [[NSView alloc] init];
  [side setTranslatesAutoresizingMaskIntoConstraints:NO];
  [side setWantsLayer:YES];
  [side.layer setBackgroundColor:[[MWMTheme surface] CGColor]];
  self.rail = [NSStackView stackViewWithViews:@[]];
  [self.rail setOrientation:NSUserInterfaceLayoutOrientationVertical];
  [self.rail setAlignment:NSLayoutAttributeLeading];
  [self.rail setSpacing:4];
  [self.rail setTranslatesAutoresizingMaskIntoConstraints:NO];
  NSTextField *heading = [MWMComponents labelWithText:@"Welcome to MWM" font:[MWMTheme fontHeading] color:[MWMTheme textPrimary]];
  [heading setTranslatesAutoresizingMaskIntoConstraints:NO];
  NSImageView *logo = [NSImageView imageViewWithImage:[[NSBundle mainBundle] imageForResource:@"icon"] ?: [NSApp applicationIconImage]];
  [logo setTranslatesAutoresizingMaskIntoConstraints:NO];
  [logo setIdentifier:@"welcome-logo"];
  [logo setAccessibilityLabel:@"MWM"];
  [side addSubview:logo]; [side addSubview:heading]; [side addSubview:self.rail];

  self.picture = [[MWMWelcomePicture alloc] initWithFrame:NSZeroRect];
  [self.picture setTranslatesAutoresizingMaskIntoConstraints:NO];
  self.titleLabel = [MWMComponents labelWithText:@"" font:[MWMTheme fontTitle] color:[MWMTheme textPrimary]];
  self.bodyLabel = [MWMComponents wrappingLabelWithText:@"" size:13 color:[MWMTheme textSecondary] weight:NSFontWeightRegular];
  self.chip = [MWMChipView chipWithText:@"" color:[MWMTheme accent]];
  self.detectButton = [MWMComponents secondaryButtonWithTitle:@"Detect screens" symbol:@"arrow.clockwise" target:self action:@selector(detect:)];
  [self.detectButton setIdentifier:@"welcome-detect"];
  [self.detectButton setToolTip:@"Look at the connected screens again"];
  self.chipRow = [NSStackView stackViewWithViews:@[self.chip, self.detectButton]];
  [self.chipRow setSpacing:MWMSpacingM];
  [self.chipRow setAlignment:NSLayoutAttributeCenterY];
  self.nameField = [MWMNameField nameFieldWithPlaceholder:@"default" identifier:@"welcome-profile-name" compact:NO];
  [self.nameField setDelegate:self];
  [self.nameField.widthAnchor constraintEqualToConstant:240].active = YES;
  self.nameNote = [MWMComponents labelWithText:@"" font:[MWMTheme fontSmall] color:[MWMTheme danger]];
  NSTextField *nameCaption = [MWMComponents labelWithText:@"Profile name" font:[MWMTheme fontBodyStrong] color:[MWMTheme textPrimary]];
  self.nameRow = [NSStackView stackViewWithViews:@[nameCaption, self.nameField, self.nameNote]];
  [self.nameRow setSpacing:MWMSpacingM];
  [self.nameRow setAlignment:NSLayoutAttributeCenterY];
  NSStackView *right = [NSStackView stackViewWithViews:@[self.picture, self.titleLabel, self.bodyLabel, self.chipRow, self.nameRow]];
  [right setOrientation:NSUserInterfaceLayoutOrientationVertical];
  [right setAlignment:NSLayoutAttributeLeading];
  [right setSpacing:6];
  [right setCustomSpacing:16 afterView:self.picture];
  [right setCustomSpacing:12 afterView:self.bodyLabel];
  [right setTranslatesAutoresizingMaskIntoConstraints:NO];

  self.skipButton = [MWMComponents secondaryButtonWithTitle:@"Skip tour" target:self action:@selector(skip:)];
  [self.skipButton setIdentifier:@"welcome-skip"];
  self.backButton = [MWMComponents secondaryButtonWithTitle:@"Back" target:self action:@selector(back:)];
  [self.backButton setIdentifier:@"welcome-back"];
  self.nextButton = [MWMComponents accentButtonWithTitle:@"Next" symbol:nil target:self action:@selector(next:)];
  [self.nextButton setIdentifier:@"welcome-next"];
  NSStackView *footer = [NSStackView stackViewWithViews:@[self.skipButton, [MWMComponents spacer], self.backButton, self.nextButton]];
  [footer setSpacing:MWMSpacingS];
  [footer setTranslatesAutoresizingMaskIntoConstraints:NO];

  NSView *line = [MWMComponents separator];
  [line setTranslatesAutoresizingMaskIntoConstraints:NO];
  [self addSubview:side]; [self addSubview:right]; [self addSubview:footer]; [self addSubview:line];
  NSView *vline = [MWMComponents separator];
  [vline setTranslatesAutoresizingMaskIntoConstraints:NO];
  [self addSubview:vline];
  [NSLayoutConstraint activateConstraints:@[
    [self.widthAnchor constraintEqualToConstant:kWelcomeWidth],
    [side.leadingAnchor constraintEqualToAnchor:self.leadingAnchor], [side.topAnchor constraintEqualToAnchor:self.topAnchor],
    [side.bottomAnchor constraintEqualToAnchor:line.topAnchor], [side.widthAnchor constraintEqualToConstant:kRailWidth],
    [vline.leadingAnchor constraintEqualToAnchor:side.trailingAnchor], [vline.topAnchor constraintEqualToAnchor:self.topAnchor], [vline.bottomAnchor constraintEqualToAnchor:line.topAnchor], [vline.widthAnchor constraintEqualToConstant:1],
    [logo.leadingAnchor constraintEqualToAnchor:side.leadingAnchor constant:20], [logo.topAnchor constraintEqualToAnchor:side.topAnchor constant:22], [logo.widthAnchor constraintEqualToConstant:56], [logo.heightAnchor constraintEqualToConstant:56],
    [heading.leadingAnchor constraintEqualToAnchor:side.leadingAnchor constant:20], [heading.topAnchor constraintEqualToAnchor:logo.bottomAnchor constant:10],
    [self.rail.leadingAnchor constraintEqualToAnchor:side.leadingAnchor constant:10], [self.rail.trailingAnchor constraintEqualToAnchor:side.trailingAnchor constant:-10],
    [self.rail.topAnchor constraintEqualToAnchor:heading.bottomAnchor constant:18],
    [right.leadingAnchor constraintEqualToAnchor:side.trailingAnchor constant:24], [right.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-24], [right.topAnchor constraintEqualToAnchor:self.topAnchor constant:24],
    [self.picture.widthAnchor constraintEqualToAnchor:right.widthAnchor], [self.picture.heightAnchor constraintEqualToConstant:kPictureHeight],
    [self.bodyLabel.widthAnchor constraintEqualToAnchor:right.widthAnchor],
    [line.leadingAnchor constraintEqualToAnchor:self.leadingAnchor], [line.trailingAnchor constraintEqualToAnchor:self.trailingAnchor], [line.heightAnchor constraintEqualToConstant:1],
    [line.bottomAnchor constraintEqualToAnchor:footer.topAnchor constant:-14], [self.heightAnchor constraintEqualToConstant:kWelcomeHeight],
    [footer.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:20], [footer.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-20],
    [footer.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-14], [footer.heightAnchor constraintEqualToConstant:28],
  ]];
  [self.bodyLabel setPreferredMaxLayoutWidth:kWelcomeWidth - kRailWidth - 48];
  self.step = 0;
}

- (void)setStep:(NSInteger)step {
  NSArray *steps = WelcomeSteps();
  _step = MAX(0, MIN(step, (NSInteger)[steps count] - 1));
  NSDictionary *s = steps[_step];
  for (NSView *v in [self.rail.arrangedSubviews copy]) { [self.rail removeArrangedSubview:v]; [v removeFromSuperview]; }
  for (NSUInteger i = 0; i < [steps count]; i++) {
    NSView *row = [self railRowForStep:i step:steps[i] selected:(NSInteger)i == _step];
    [self.rail addArrangedSubview:row];
    [[row.widthAnchor constraintEqualToAnchor:self.rail.widthAnchor] setActive:YES];
  }
  [self.picture setStep:_step];
  [self.titleLabel setStringValue:s[@"title"]];
  [self.bodyLabel setStringValue:s[@"body"]];
  [self.chip setText:s[@"chip"]];
  [self.detectButton setHidden:_step != 1];
  [self.chipRow setHidden:_step == kWelcomeStepCount - 1];
  [self.nameRow setHidden:_step != kWelcomeStepCount - 1];
  [self.picture setProfileName:[self profileName]];
  BOOL last = _step == (NSInteger)[steps count] - 1;
  [self.nextButton setTitle:last ? @"Open Settings" : @"Next"];
  [self.backButton setHidden:_step == 0];
  [self.skipButton setHidden:last];
}

// What the first profile is called: what was typed, or "default".
- (NSString *)profileName {
  NSString *typed = [MWMProfiles trimmedName:[self.nameField stringValue] ?: @""];
  return [typed length] > 0 ? typed : @"default";
}

- (void)controlTextDidChange:(NSNotification *)note {
  [self.nameField setInvalid:NO];
  [self.nameNote setStringValue:@""];
  [self.picture setProfileName:[self profileName]];
}

// Looks at the connected screens again: the picture and the count follow what is plugged in now.
- (void)detect:(id)sender {
  self.step = 1;
  NSUInteger count = MAX([[MWMDisplays connected] count], (NSUInteger)1);
  [self.chip setText:[NSString stringWithFormat:@"Detected %lu screen%@", (unsigned long)count, count == 1 ? @"" : @"s"]];
}

- (void)railClicked:(NSButton *)button { self.step = [button tag]; }
- (void)back:(id)sender { self.step = self.step - 1; }
- (void)next:(id)sender {
  if (self.step >= kWelcomeStepCount - 1) {
    NSString *problem = [MWMProfiles problemWithName:[MWMProfiles freeNameFrom:[self profileName]] except:nil];   // a taken name just gets a number
    if (problem != nil) { [self.nameField setInvalid:YES]; [self.nameNote setStringValue:problem]; return; }
    if (self.onFinish) self.onFinish(YES);
    return;
  }
  self.step = self.step + 1;
}
- (void)skip:(id)sender { if (self.onFinish) self.onFinish(NO); }

@end

#pragma mark - The window

static BOOL sPending = NO;

@implementation MWMWelcomeWindow

+ (void)noteLaunchWithNoConfiguration {
  if ([[NSUserDefaults standardUserDefaults] boolForKey:kWelcomeShownKey]) return;
  sPending = YES;
}

+ (BOOL)isPending { return sPending; }

// The bundled defaults with every connected screen named, saved as a profile under this name and made the one MWM uses.
// Answers the name it was saved under (a free one), or nil.
+ (NSString *)createFirstProfileNamed:(NSString *)name error:(NSError **)error {
  NSString *wanted = [MWMProfiles trimmedName:name ?: @""];
  if ([wanted length] == 0) wanted = @"default";
  NSString *path = [[NSBundle mainBundle] pathForResource:@"default" ofType:@"slate"];
  NSString *legacy = path ? [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil] : nil;
  MWMConfigDocument *document = legacy ? [MWMLegacyMigration documentFromLegacySource:legacy warnings:[NSMutableArray array]] : nil;
  if (document == nil) document = [[MWMConfigDocument alloc] init];
  NSArray<MWMDisplay *> *connected = [MWMDisplays connected];
  for (MWMDisplay *display in connected) {
    NSString *screenName = [MWMDisplays suggestedNameForDisplay:display in:connected];
    BOOL taken = NO;
    for (MWMConfigEntry *entry in document.monitors) if ([entry.name isEqualToString:screenName]) taken = YES;
    if (!taken) [document.monitors addObject:[MWMConfigEntry entryWithName:screenName value:[MWMDisplays roleForDisplay:display in:connected]]];
  }
  NSString *final = [MWMProfiles freeNameFrom:wanted];
  if (![MWMProfiles createNamed:final text:[document stringRepresentation] error:error]) return nil;
  [MWMProfiles setActiveName:final];
  return final;
}

+ (void)resetForTests {
  sPending = NO;
  [[NSUserDefaults standardUserDefaults] removeObjectForKey:kWelcomeShownKey];
}

+ (void)showIfPending {
  if (!sPending) return;
  sPending = NO;
  [[NSUserDefaults standardUserDefaults] setBool:YES forKey:kWelcomeShownKey];
  [self showWindow];
}

+ (void)showWindow {
  static NSWindow *window;
  MWMWelcomeView *view = [MWMWelcomeView welcomeView];
  [view layoutSubtreeIfNeeded];
  NSSize size = view.frame.size;
  window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, size.width, size.height) styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable backing:NSBackingStoreBuffered defer:NO];
  [window setTitle:@"Welcome to MWM"];
  [window setReleasedWhenClosed:NO];
  [window setTitlebarAppearsTransparent:YES];
  [window setContentView:view];
  [window center];
  __weak NSWindow *weakWindow = window;
  __weak MWMWelcomeView *weakView = view;
  view.onFinish = ^(BOOL openSettings) {
    [weakWindow close];
    if (openSettings) {
      NSError *error = nil;
      if ([MWMWelcomeWindow createFirstProfileNamed:weakView.profileName error:&error] == nil) MWMLogger(@"Welcome: the first profile wasn't created: %@", [error localizedDescription]);
      [(NSObject *)[NSApp delegate] performSelector:@selector(configureMWM) withObject:nil afterDelay:0];
    }
  };
  [NSApp activateIgnoringOtherApps:YES];
  [window makeKeyAndOrderFront:nil];
}

@end
