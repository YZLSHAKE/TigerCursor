#import <dlfcn.h>
// WindowServer keeps global registrations after the client exits. Save the
// actual arrow before replacing it, and restore it when leaving desktop mode.
static BOOL customArrow(NSImage *cursorImage, CGPoint hotSpot) {
    static NSArray *original;
    static CGSize size;
    static CGPoint hot;
    static NSUInteger frames;
    static CGFloat delay;
    if (!cursorImage && !original) return NO;
    int (*connection)(void)=dlsym(RTLD_DEFAULT,"CGSMainConnectionID");
    int (*copy)(int,const char*,CGSize*,CGPoint*,NSUInteger*,CGFloat*,CFArrayRef*)=dlsym(RTLD_DEFAULT,"CGSCopyRegisteredCursorImages");
    int (*install)(int,const char*,bool,bool,CGSize,CGPoint,NSUInteger,CGFloat,CFArrayRef,int*)=dlsym(RTLD_DEFAULT,"CGSRegisterCursorWithImages");
    if (!connection || !copy || !install) return NO;
    int cid=connection(),seed=0;
    const char *arrow="com.apple.coregraphics.ArrowS";
    if (!cursorImage) {
        if (!install(cid,arrow,true,true,size,hot,frames,delay,(__bridge CFArrayRef)original,&seed)) original=nil;
        return NO;
    }
    if (!cursorImage.valid) return NO;
    NSArray *prior=original;
    if (!prior) {
        CFArrayRef saved=NULL;
        if (copy(cid,arrow,&size,&hot,&frames,&delay,&saved) || !saved) return NO;
        prior=CFBridgingRelease(saved);
        if (!prior.count) return NO;
    }
    NSMutableArray *images=[NSMutableArray array];
    for (int pixels=32;pixels<=64;pixels*=2) {
        NSBitmapImageRep *rep=[[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:pixels
            pixelsHigh:pixels bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO
            colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
        rep.size=NSMakeSize(32,32);
        [NSGraphicsContext saveGraphicsState];
        NSGraphicsContext.currentContext=[NSGraphicsContext graphicsContextWithBitmapImageRep:rep];
        CGFloat f=30/MAX(1,MAX(cursorImage.size.width,cursorImage.size.height));
        CGFloat w=cursorImage.size.width*f,h=cursorImage.size.height*f;
        [cursorImage drawInRect:NSMakeRect(16-w/2,16-h/2,w,h) fromRect:NSZeroRect
                      operation:NSCompositingOperationSourceOver fraction:1];
        [NSGraphicsContext restoreGraphicsState];
        [images addObject:(__bridge id)rep.CGImage];
    }
    if (install(cid,arrow,true,true,CGSizeMake(32,32),hotSpot,1,.1,(__bridge CFArrayRef)images,&seed)) return NO;
    original=prior;
    return YES;
}
static BOOL fishArrow(NSImage *fish) {
    // The fish nose sits six points from the top left.
    return customArrow(fish, CGPointMake(6,6));
}
