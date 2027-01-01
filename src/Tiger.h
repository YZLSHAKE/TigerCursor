#import <AppKit/AppKit.h>
#import <QuartzCore/QuartzCore.h>

@interface PCTiger : NSObject
+ (NSArray<Class> *)companions;
@property(nonatomic) BOOL stage, smart;
+ (NSArray<NSString *> *)actionNames;
+ (NSArray<NSNumber *> *)favorites;
+ (NSArray<Class> *)catCoats;
+ (NSArray<Class> *)bunnyCoats;
+ (NSString *)displayName;
+ (NSString *)tagline;
+ (NSString *)profile;
+ (NSImage *)pose:(NSInteger)pose phase:(double)phase pixels:(int)pixels;
+ (double)duration:(NSInteger)gesture;
+ (BOOL)canLeap;
+ (NSArray<NSDictionary *> *)customCompanions;
+ (NSDictionary *)importCustomCompanionFromURL:(NSURL *)url;
+ (BOOL)removeCustomCompanion:(NSString *)customID;
+ (NSImage *)customThumbnail:(NSString *)customID pixels:(int)pixels;
+ (instancetype)companionWithID:(NSString *)identifier;
+ (NSImage *)customPointerImage;
+ (BOOL)importCustomPointerFromURL:(NSURL *)url;
+ (void)removeCustomPointer;
+ (void)useTemporaryStorageForTest;
+ (void)cleanupTemporaryStorage;
@property (nonatomic, copy, readonly) NSString *customID;
@property (nonatomic, copy, readonly) NSString *companionID;
@property (nonatomic, copy, readonly) NSString *companionName;
@property (nonatomic, copy, readonly) NSString *companionTagline;
@property (nonatomic, readonly) NSImage *picture;
@property (nonatomic, readonly) NSRect rect;
@property (nonatomic, readonly) BOOL idleGesture, tailSway;
- (NSImage *)portrait;
- (NSImage *)renderPose:(NSInteger)pose phase:(double)phase pixels:(int)pixels;
- (void)performGesture:(NSInteger)gesture at:(CFTimeInterval)now;
- (BOOL)step:(CFTimeInterval)now point:(NSPoint)point bounds:(NSRect)bounds
       reset:(BOOL)reset buttons:(NSUInteger)buttons scroll:(NSInteger)scroll
        drag:(BOOL)drag size:(NSInteger)size reduced:(BOOL)reduced;
@end
