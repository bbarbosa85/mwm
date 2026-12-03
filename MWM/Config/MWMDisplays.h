//
//  MWMDisplays.h
//  Slate
//
//  The connected displays, and screen "roles": a way to name a screen that
//  doesn't change when you dock or undock. A role is written in a monitors
//  entry as "display: built-in" or "display: Samsung Odyssey 2560x1440 #2" and
//  is turned into a screen reference MWM understands when the config loads.
//
//  This program is free software: you can redistribute it and/or modify
//  it under the terms of the GNU General Public License as published by
//  the Free Software Foundation, either version 3 of the License, or
//  (at your option) any later version.
//
//  This program is distributed in the hope that it will be useful,
//  but WITHOUT ANY WARRANTY; without even the implied warranty of
//  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
//  GNU General Public License for more details.
//
//  You should have received a copy of the GNU General Public License
//  along with this program.  If not, see http://www.gnu.org/licenses

#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

@interface MWMDisplay : NSObject
@property (copy) NSString *name;       // the model, like "Samsung Odyssey G9"
@property (assign) NSInteger width;
@property (assign) NSInteger height;
@property (assign) BOOL builtIn;
@property (assign) CGFloat originX;    // where it sits, relative to the main display
@property (assign) CGFloat originY;    // y grows downward
+ (MWMDisplay *)displayNamed:(NSString *)name width:(NSInteger)width height:(NSInteger)height builtIn:(BOOL)builtIn x:(CGFloat)x y:(CGFloat)y;
- (NSString *)sizeText;                // "2560x1440"
@end

// How a name in `monitors` finds its screen.
typedef NS_ENUM(NSInteger, MWMDisplayReferenceKind) {
  MWMDisplayReferenceRole,     // "display: Samsung Odyssey 2560x1440 #2": by model, and size
  MWMDisplayReferenceNumber,   // "1": the Nth screen
  MWMDisplayReferenceSize,     // "5120x1440": any screen of that size
  MWMDisplayReferenceOther,    // "next", "ordered:1", anything else
};

@interface MWMDisplays : NSObject

// The connected displays, left to right (then top to bottom).
+ (NSArray<MWMDisplay *> *)connected;
// Tests pretend these displays are connected.
+ (void)setConnectedOverride:(nullable NSArray<MWMDisplay *> *)displays;

+ (BOOL)isRole:(nullable NSString *)value;

// The display a role stands for, or nil when it isn't connected. Identical
// displays are numbered left to right: "#1" is the leftmost.
+ (nullable MWMDisplay *)displayForRole:(NSString *)role in:(NSArray<MWMDisplay *> *)displays;
// The role that names this display. "#n" is added only when others look the same.
+ (NSString *)roleForDisplay:(MWMDisplay *)display in:(NSArray<MWMDisplay *> *)displays;
// What a monitors value turns into: a role becomes a screen reference (a screen
// that isn't connected becomes one that doesn't exist, so MWM uses the current
// screen); anything else is returned as it is.
+ (NSString *)referenceForValue:(NSString *)value;
+ (NSString *)referenceForValue:(NSString *)value displays:(NSArray<MWMDisplay *> *)displays;

// "monitor-built-in", "monitor-samsung", "monitor-samsung-1".
+ (NSString *)suggestedNameForDisplay:(MWMDisplay *)display in:(NSArray<MWMDisplay *> *)displays;
// How many displays share this one's model and size.
+ (NSUInteger)identicalCountForDisplay:(MWMDisplay *)display in:(NSArray<MWMDisplay *> *)displays;

// The connected display a `monitors` value points at, or nil when none does (it isn't connected, or the reference
// isn't one that names a particular screen). kind says which sort of reference it is either way.
+ (nullable MWMDisplay *)displayForReference:(NSString *)value leftToRight:(BOOL)leftToRight in:(NSArray<MWMDisplay *> *)displays kind:(nullable MWMDisplayReferenceKind *)kind;

// The display an old numeric screen reference ("0", "1") points at.
+ (nullable MWMDisplay *)displayForNumber:(NSInteger)number leftToRight:(BOOL)leftToRight in:(NSArray<MWMDisplay *> *)displays;

@end

NS_ASSUME_NONNULL_END
