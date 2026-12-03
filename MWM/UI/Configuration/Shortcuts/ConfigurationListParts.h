//
//  ConfigurationListParts.h
//
//  What the radio lists (screens, apps) share: a flipped card with a rounded border, and the look of one row's
//  highlight, separator and radio button.
//
//  This program is free software: you can redistribute it and/or modify
//  it under the terms of the GNU General Public License as published by
//  the Free Software Foundation, either version 3 of the License, or
//  (at your option) any later version.
//

#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

@interface ConfigurationListCard : NSView
- (void)refreshColors;   // after the appearance changes
@end

// Draws a row's highlight (when chosen), its bottom separator (unless last) and its radio button at the left.
void ConfigurationDrawRadioRow(NSRect bounds, BOOL chosen, BOOL last);

NS_ASSUME_NONNULL_END
