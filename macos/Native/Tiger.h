#import "Paw.h"

@interface PCTiger : NSObject
@property (nonatomic) BOOL flat;
@property (nonatomic, readonly) BOOL idleGesture, tailSway;
- (NSImage *)portrait;
- (void)reset;
- (void)performGesture:(NSInteger)gesture at:(CFTimeInterval)now;
- (BOOL)step:(CFTimeInterval)now point:(NSPoint)point bounds:(NSRect)bounds
       reset:(BOOL)reset buttons:(NSUInteger)buttons scroll:(NSInteger)scroll
        drag:(BOOL)drag size:(NSInteger)size reduced:(BOOL)reduced canvas:(PCCanvas *)canvas;
@end
