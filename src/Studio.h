#import "Tiger.h"

@protocol StudioHost
@property(nonatomic) BOOL smartFollow;
- (void)enableAndClose;
- (void)selectSize:(NSInteger)index;
- (void)selectCompanion:(Class)companion;
- (void)fish:(id)sender;
@end

@interface Studio : NSWindow <NSWindowDelegate>
- (instancetype)initWithHost:(id)host actions:(NSMenu *)actions fish:(NSImage *)fish;
- (void)syncSize:(NSInteger)size paused:(BOOL)paused fish:(BOOL)fish companion:(Class)companion;
- (void)preview:(NSInteger)pose;
- (BOOL)testPages;
@end
