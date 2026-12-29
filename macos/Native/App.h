#import "Paw.h"

#ifdef PAW_PACKS
@interface PCUpdates : NSObject
+ (NSURL *)releasesURL;
+ (NSURL *)metadataURL;
+ (NSString *)versionFromReply:(id)reply;
- (void)check:(PCModel *)model;
- (void)stop;
@end
#endif

@interface PCApp : NSObject <NSApplicationDelegate,PCStudioHost,NSMenuDelegate>
@property (nonatomic) PawTick next;
@property (nonatomic, readonly) BOOL tigerActive;
@property (nonatomic, readonly) NSInteger tigerSize;
#ifdef PAW_PACKS
@property (nonatomic) PawPacks packs;
@property (nonatomic, readonly) PCUpdates *updates;
- (BOOL)pollPackages;
- (BOOL)importPack:(NSString *)path;
- (NSString *)companionDirectory;
#endif
@property (nonatomic) BOOL testing;
@property (nonatomic) int result;
@property (nonatomic, readonly) PCModel *model;
@property (nonatomic, readonly) PCSound *sound;
@property (nonatomic, readonly) PCStudio *studio;
@property (nonatomic, readonly) PCOverlay *pet, *rear, *accessory;
@property (nonatomic, readonly) NSStatusItem *item;
@property (nonatomic, readonly) NSInteger frames;
- (void)open;
- (void)flipStudio;
- (void)drawAt:(CFTimeInterval)now;
- (void)finishTest:(int)result;
@end

@interface PCApp (Smoke)
- (void)smoke;
@end
