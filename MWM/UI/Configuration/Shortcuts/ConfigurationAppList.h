//
//  ConfigurationAppList.h
//
//  Picks the application a Focus app shortcut brings forward: a search box over a list of the installed apps (each with
//  its icon), and a last row, "Custom app name…", that turns into a text field for a name or command macOS knows.
//
//  This program is free software: you can redistribute it and/or modify
//  it under the terms of the GNU General Public License as published by
//  the Free Software Foundation, either version 3 of the License, or
//  (at your option) any later version.
//

#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

@interface ConfigurationAppList : NSView
// Each item: @"name" (without .app) and @"path". The installed apps by default; a test can set its own.
@property (copy) NSArray<NSDictionary *> *apps;
@property (copy) NSString *selected;            // the app name (or custom name) the shortcut uses
// What is typed in the search box; kept by the editor so a rebuild doesn't lose it.
@property (copy) NSString *query;
@property (assign, readonly) BOOL customMode;   // the last row is open as a text field
// An app was clicked (or Return picked one): the list is rebuilt around it.
@property (copy, nullable) void (^onChoose)(NSString *name);
// The custom name was typed: no rebuild, so the field keeps focus.
@property (copy, nullable) void (^onType)(NSString *name);
+ (NSArray<NSDictionary *> *)installedApplications;
- (BOOL)control:(NSControl *)control textView:(NSTextView *)textView doCommandBySelector:(SEL)selector;
+ (instancetype)listSelecting:(NSString *)selected;
@end

NS_ASSUME_NONNULL_END
