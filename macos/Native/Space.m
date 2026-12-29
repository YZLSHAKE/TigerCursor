#import "Paw.h"
#import <ScreenCaptureKit/ScreenCaptureKit.h>

// Called by one background worker only. No system permission prompt is ever
// initiated here. The foreground switch in Studio is the only request path.
BOOL PCPaintSpace(CGImageRef frame, int width, int height, uint32_t *pixels) {
    if (!frame || !pixels || width!=320 || height!=224) return NO;
    CGColorSpaceRef colors=CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx=CGBitmapContextCreate(pixels,width,height,8,4*width,colors,
        kCGBitmapByteOrder32Little | (CGBitmapInfo)kCGImageAlphaPremultipliedFirst);
    CGColorSpaceRelease(colors);
    if (!ctx) return NO;
    CGContextSetInterpolationQuality(ctx,kCGInterpolationNone);
    CGContextDrawImage(ctx,CGRectMake(0,0,width,height),frame);
    CGContextRelease(ctx);
    return YES;
}

__attribute__((visibility("default")))
int PawReadSpace(int displayID,int x,int y,int w,int h,int width,int height,uint32_t *pixels) {
    @autoreleasepool {
        if (x<0 || y<0 || w<1 || w>1024 || h<1 || h>800 || !pixels ||
            width!=320 || height!=224 || !CGPreflightScreenCaptureAccess()) return 0;
        dispatch_semaphore_t done=dispatch_semaphore_create(0);
        __block id snapshot=nil;
        // Capture a single rectangle in display-local points. A late callback
        // only retains the system image and never touches the caller's buffer.
        [SCShareableContent getShareableContentExcludingDesktopWindows:YES onScreenWindowsOnly:YES
            completionHandler:^(SCShareableContent *content,NSError *error) {
                SCDisplay *target=nil;
                for (SCDisplay *display in content.displays)
                    if (display.displayID==(CGDirectDisplayID)displayID) { target=display; break; }
                if (error || !target) { dispatch_semaphore_signal(done); return; }
                SCContentFilter *filter=[[SCContentFilter alloc] initWithDisplay:target excludingWindows:@[]];
                SCStreamConfiguration *config=[SCStreamConfiguration new];
                config.showsCursor=NO;
                config.sourceRect=CGRectMake(x,y,w,h);
                config.width=width;config.height=height;
                config.preservesAspectRatio=NO;
                [SCScreenshotManager captureImageWithFilter:filter configuration:config
                    completionHandler:^(CGImageRef image,NSError *failure) {
                        if (!failure && image) snapshot=(__bridge id)image;
                        dispatch_semaphore_signal(done);
                    }];
            }];
        if (dispatch_semaphore_wait(done,dispatch_time(DISPATCH_TIME_NOW,500*NSEC_PER_MSEC))) return 0;
        return PCPaintSpace((__bridge CGImageRef)snapshot,width,height,pixels)?1:0;
    }
}
