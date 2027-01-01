#import "Tiger.h"

@protocol StudioHost
@property(nonatomic) BOOL smartFollow;
@property(nonatomic) BOOL launchAtLogin;
- (void)enableAndClose;
- (void)selectSize:(NSInteger)index;
- (void)selectOutlineWidth:(double)width liveOnly:(BOOL)liveOnly;
- (void)selectShadowStrength:(double)strength liveOnly:(BOOL)liveOnly;
- (void)selectCompanionID:(NSString *)companionID;
- (void)selectPointerMode:(NSInteger)mode;
- (void)reloadCustomPointer;
- (void)companionCatalogChanged;
@end

@interface Studio : NSWindow <NSWindowDelegate>
- (instancetype)initWithHost:(id)host actions:(NSMenu *)actions pointers:(NSArray<NSImage *> *)pointers;
- (void)syncSize:(NSInteger)size outlineWidth:(double)outlineWidth shadowStrength:(double)shadowStrength
          paused:(BOOL)paused pointerMode:(NSInteger)mode
   customPointer:(NSImage *)customPointer companion:(PCTiger *)companion;
- (void)importCompanionSheet;
- (void)importPointerSheet;
- (void)preview:(NSInteger)pose;
- (BOOL)testPages;
@end
