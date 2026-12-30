#import <AppKit/AppKit.h>
#import <QuartzCore/QuartzCore.h>

@interface PCTiger : NSObject
+ (NSArray<Class> *)companions;
@property(nonatomic) BOOL stage, smart;
+ (NSArray<NSString *> *)actionNames;
+ (NSArray<NSNumber *> *)favorites;
+ (NSArray<Class> *)catCoats;
+ (NSString *)displayName;
+ (NSString *)tagline;
+ (NSString *)profile;
+ (NSImage *)pose:(NSInteger)pose phase:(double)phase pixels:(int)pixels;
+ (double)duration:(NSInteger)gesture;
@property (nonatomic, readonly) NSImage *picture;
@property (nonatomic, readonly) NSRect rect;
@property (nonatomic, readonly) BOOL idleGesture, tailSway;
- (NSImage *)portrait;
- (void)performGesture:(NSInteger)gesture at:(CFTimeInterval)now;
- (BOOL)step:(CFTimeInterval)now point:(NSPoint)point bounds:(NSRect)bounds
       reset:(BOOL)reset buttons:(NSUInteger)buttons scroll:(NSInteger)scroll
        drag:(BOOL)drag size:(NSInteger)size reduced:(BOOL)reduced;
@end
