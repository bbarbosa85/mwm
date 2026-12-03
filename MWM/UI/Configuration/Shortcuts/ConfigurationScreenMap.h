//
//  ConfigurationScreenMap.h
//
//  Picks a screen for a shortcut: a row of small cards, one for each screen (a monitor shape in its proportions, its
//  name and size), then "Current screen" or the extra choices, then "Manage displays…". The cards wrap onto a second line
//  when there are many. A screen that is named but not connected is a card too, marked as such.
//
//  This program is free software: you can redistribute it and/or modify
//  it under the terms of the GNU General Public License as published by
//  the Free Software Foundation, either version 3 of the License, or
//  (at your option) any later version.
//

#import <Cocoa/Cocoa.h>

@class MWMDisplay;

NS_ASSUME_NONNULL_BEGIN

@interface ConfigurationScreenMap : NSView
// Each item: @"value" (what to write), @"title" (the name shown), and optionally @"display" (an MWMDisplay, drawn on the
// desk), @"isNew" (YES for a screen with no name yet).
@property (copy) NSArray<NSDictionary *> *screens;
// Cards for choices that are not a screen, after Current screen: @"value", @"title", @"subtitle" and @"symbol".
@property (copy) NSArray<NSDictionary *> *extras;
// Whether "Current screen" is offered (a throw has to go somewhere else).
@property (assign) BOOL showsCurrent;
@property (copy) NSString *selected;            // a value, or "" for the current screen
@property (copy, nullable) void (^onChoose)(NSString *value);
@property (copy, nullable) void (^onManage)(void);
+ (instancetype)mapWithScreens:(NSArray<NSDictionary *> *)screens selected:(NSString *)selected;
@end

NS_ASSUME_NONNULL_END
