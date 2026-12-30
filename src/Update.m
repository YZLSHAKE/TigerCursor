#import "Update.h"
static NSString *PCAppVersion(void) {
    return [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
}

// Manual only. Never execute a release asset or trust a URL from the metadata.
@implementation PCUpdates {
    NSURLSessionDataTask *_task;
}
+ (NSURL *)releasesURL {
    return [NSURL URLWithString:@"https://github.com/YZLSHAKE/TigerCursor/releases"];
}
+ (NSURL *)metadataURL {
    return [NSURL URLWithString:@"https://api.github.com/repos/YZLSHAKE/TigerCursor/releases/latest"];
}
+ (NSString *)versionFromReply:(id)reply {
    if (![reply isKindOfClass:NSDictionary.class]) return nil;
    NSString *tag=reply[@"tag_name"];
    if (![tag isKindOfClass:NSString.class] || tag.length>40 ||
        ![reply[@"draft"] isEqual:@NO] || ![reply[@"prerelease"] isEqual:@NO]) return nil;
    if ([tag hasPrefix:@"v"]) tag=[tag substringFromIndex:1];
    NSArray *parts=[tag componentsSeparatedByString:@"."];
    if (parts.count!=3) return nil;
    NSCharacterSet *invalid=[[NSCharacterSet characterSetWithCharactersInString:@"0123456789"] invertedSet];
    for (NSString *part in parts)
        if (!part.length || [part rangeOfCharacterFromSet:invalid].location!=NSNotFound) return nil;
    return tag;
}
- (void)stop {
    [_task cancel];
    _task=nil;
}
- (void)check {
    if (_task) return;
    NSURLRequest *request=[NSURLRequest requestWithURL:PCUpdates.metadataURL
        cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:12];
    __weak PCUpdates *weak=self;
    _task=[NSURLSession.sharedSession dataTaskWithRequest:request completionHandler:^(NSData *data,NSURLResponse *response,NSError *error) {
        NSInteger status=[(NSHTTPURLResponse *)response statusCode];
        id reply=!error && status==200 && data.length && data.length<=1048576 ?
            [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        NSString *version=[PCUpdates versionFromReply:reply];
        dispatch_async(dispatch_get_main_queue(),^{
            PCUpdates *owner=weak;
            if (!owner || !owner->_task) return;
            BOOL zh=[NSLocale.preferredLanguages.firstObject hasPrefix:@"zh"];
            NSAlert *alert=[NSAlert new];
            alert.messageText=[NSString stringWithFormat:@"TigerCursor  %@",PCAppVersion()];
            if (version) {
                BOOL newer=[version compare:PCAppVersion() options:NSNumericSearch]==NSOrderedDescending;
                alert.informativeText=newer ?
                    [NSString stringWithFormat:zh ? @"发现免费更新 %@。可前往 GitHub 查看发布说明。" : @"Free update %@ available on GitHub.",version] :
                    (zh ? @"已是最新版本。" : @"You are up to date.");
            } else if (status==404) {
                alert.informativeText=zh ? @"暂未找到公开的正式版本。" : @"No public release found.";
            } else {
                alert.informativeText=zh ? @"暂时无法检查更新，请稍后重试。" : @"Could not check for updates. Try again later.";
            }
            [alert addButtonWithTitle:zh ? @"关闭" : @"Close"];
            if (version) [alert addButtonWithTitle:@"GitHub Releases"];
            if ([alert runModal]==NSAlertSecondButtonReturn)
                [NSWorkspace.sharedWorkspace openURL:PCUpdates.releasesURL];
            owner->_task=nil;
        });
    }];
    [_task resume];
}
@end
