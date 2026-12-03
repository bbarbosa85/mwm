//
//  ConfigurationScreenMap.h
//
//  Picks a screen for a shortcut: the connected displays drawn where they sit on the desk, one of them clickable,
//  with "Current screen" and "Manage displays…" under the picture. A screen that is named but not connected gets a
//  chip instead, since it has no place on the desk.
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
// Chips for choices that are not a screen, after Current screen: @"value", @"title" and @"symbol".
@property (copy) NSArray<NSDictionary *> *extras;
// Whether "Current screen" is offered (a throw has to go somewhere else).
@property (assign) BOOL showsCurrent;
@property (copy) NSString *selected;            // a value, or "" for the current screen
@property (copy, nullable) void (^onChoose)(NSString *value);
@property (copy, nullable) void (^onManage)(void);
+ (instancetype)mapWithScreens:(NSArray<NSDictionary *> *)screens selected:(NSString *)selected;
@end

NS_ASSUME_NONNULL_END
