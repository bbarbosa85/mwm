//
//  ConfigurationListParts.m
//
//  This program is free software: you can redistribute it and/or modify
//  it under the terms of the GNU General Public License as published by
//  the Free Software Foundation, either version 3 of the License, or
//  (at your option) any later version.
//

#import "ConfigurationListParts.h"
#import "MWMTheme.h"

@implementation ConfigurationListCard
- (instancetype)initWithFrame:(NSRect)frame {
  if ((self = [super initWithFrame:frame])) {
    [self setWantsLayer:YES];
    [self.layer setCornerRadius:MWMRadiusM];
    [self.layer setMasksToBounds:YES];
    [self.layer setBorderWidth:1];
    [self refreshColors];
  }
  return self;
}
- (BOOL)isFlipped { return YES; }
- (void)refreshColors {
  [self.layer setBorderColor:[[MWMTheme stroke] CGColor]];
  [self.layer setBackgroundColor:[[MWMTheme surface] CGColor]];
}
- (void)viewDidChangeEffectiveAppearance { [super viewDidChangeEffectiveAppearance]; [self refreshColors]; }
@end

void ConfigurationDrawRadioRow(NSRect bounds, BOOL chosen, BOOL last) {
  NSColor *accent = [MWMTheme accent];
  if (chosen) { [[MWMTheme tint:accent opacity:0.12] setFill]; NSRectFillUsingOperation(bounds, NSCompositingOperationSourceOver); }
  if (!last) { [[MWMTheme stroke] setFill]; NSRectFillUsingOperation(NSMakeRect(0, NSHeight(bounds) - 1, NSWidth(bounds), 1), NSCompositingOperationSourceOver); }
  NSRect dot = NSMakeRect(14, (NSHeight(bounds) - 14) / 2, 14, 14);
  NSBezierPath *ring = [NSBezierPath bezierPathWithOvalInRect:NSInsetRect(dot, 0.75, 0.75)];
  [ring setLineWidth:1.5];
  [(chosen ? accent : [MWMTheme textTertiary]) setStroke]; [ring stroke];
  if (chosen) { [accent setFill]; [[NSBezierPath bezierPathWithOvalInRect:NSInsetRect(dot, 4, 4)] fill]; }
}
