#import <AppKit/AppKit.h>
@interface PCUpdates : NSObject
+ (NSURL *)releasesURL;
+ (NSURL *)metadataURL;
+ (NSString *)versionFromReply:(id)reply;
- (void)check;
- (void)stop;
@end
