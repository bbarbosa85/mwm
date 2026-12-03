//
//  MWMWelcomeWindow.h
//
//  The first-launch welcome: a short tour in four steps (your screens, the shortcuts you start with, making your own,
//  profiles). Steps are listed on the left, with a picture and a few lines for the one you are on. It is shown once,
//  when MWM starts with no configuration of any kind, and can be skipped.
//
//  This program is free software: you can redistribute it and/or modify
//  it under the terms of the GNU General Public License as published by
//  the Free Software Foundation, either version 3 of the License, or
//  (at your option) any later version.
//

#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

@interface MWMWelcomeView : NSView
@property (assign, nonatomic) NSInteger step;                       // 0 to 4
@property (readonly) NSString *profileName;                         // what was typed on the last step, or "default"
@property (copy, nullable) void (^onFinish)(BOOL openSettings);     // Skip tour, or the last step's Open Settings
+ (instancetype)welcomeView;
@end

@interface MWMWelcomeWindow : NSObject
// Called while MWM loads, before anything creates the profiles folder: remembers that this is a first launch, unless the
// welcome was shown before.
+ (void)noteLaunchWithNoConfiguration;
+ (BOOL)isPending;
// Shows the welcome when a first launch was noted. Open Settings finishes by calling `configureMWM` on the app delegate.
+ (void)showIfPending;
+ (void)showWindow;
// Saves the defaults, with the connected screens named, as a profile and makes it the running one. Answers its name.
+ (nullable NSString *)createFirstProfileNamed:(NSString *)name error:(NSError **)error;
// Tests: forget what was noted and shown.
+ (void)resetForTests;
@end

NS_ASSUME_NONNULL_END
