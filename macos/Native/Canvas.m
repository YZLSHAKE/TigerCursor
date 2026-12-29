#import "Paw.h"

NSImage *PCSymbol(NSString *name, CGFloat size) {
    NSImage *i=[NSImage imageWithSystemSymbolName:name accessibilityDescription:nil];
    return [i imageWithSymbolConfiguration:
        [NSImageSymbolConfiguration configurationWithPointSize:size weight:NSFontWeightMedium]];
}
NSUInteger PCButtons(NSUInteger bits, NSEventModifierFlags flags) {
    if ((bits&1) && (flags&NSEventModifierFlagOption)) return 4;
    if ((bits&1) && (flags&NSEventModifierFlagControl)) return 2;
    return bits&7;
}
uint32_t PCScreenID(NSScreen *screen) {
    return [screen.deviceDescription[@"NSScreenNumber"] unsignedIntValue];
}
NSScreen *PCScreen(NSPoint point, uint32_t fixedDisplay) {
    NSArray<NSScreen *> *all=NSScreen.screens;
    if (fixedDisplay) {
        for (NSScreen *s in all) if (PCScreenID(s)==fixedDisplay) return s;
        // A pinned display was disconnected. Preserve the remembered ID.
        return all.firstObject;
    }
    for (NSScreen *s in all) if (NSPointInRect(point,s.frame)) return s;
    return NSScreen.mainScreen ?: all.firstObject;
}
NSPoint PCLocal(NSPoint point, NSRect frame) {
    return NSMakePoint(point.x-NSMinX(frame),NSMaxY(frame)-point.y);
}

static NSColor *rgb(unsigned hex, CGFloat alpha) {
    return [NSColor colorWithSRGBRed:((hex>>16)&255)/255.0 green:((hex>>8)&255)/255.0
                               blue:(hex&255)/255.0 alpha:alpha];
}
static void shine(CGFloat x, CGFloat y, CGFloat size, NSColor *color) {
    NSBezierPath *star=[NSBezierPath bezierPath];
    for (int i=0;i<8;i++) {
        double a=M_PI_4*i, r=i%2 ? size*.32 : size;
        NSPoint p=NSMakePoint(x+cos(a)*r,y+sin(a)*r*1.25);
        if (!i) [star moveToPoint:p]; else [star lineToPoint:p];
    }
    [star closePath]; [color setFill]; [star fill];
}

@implementation PCCanvas {
    NSPoint _points[12];
    NSInteger _count;
    NSImage *_background;
}
- (BOOL)isFlipped { return YES; }
- (BOOL)mouseDownCanMoveWindow { return NO; }
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return _stage; }
- (void)mouseDown:(NSEvent *)e { if (_input) _input(PCButtons(1,e.modifierFlags),0); }
- (void)rightMouseDown:(NSEvent *)e { if (_input) _input(2,0); }
- (void)otherMouseDown:(NSEvent *)e { if (e.buttonNumber==2 && _input) _input(4,0); }
- (void)scrollWheel:(NSEvent *)e {
    if (!_input || e.momentumPhase!=NSEventPhaseNone) return;
    CGFloat d=e.scrollingDeltaY ?: e.scrollingDeltaX;
    if (d!=0) _input(0,d>0 ? -120 : 120);
}
- (void)clearTrail { _count=0; }
- (void)shiftTrail:(NSPoint)offset {
    for (NSInteger i=0;i<_count;i++) {
        _points[i].x+=offset.x;
        _points[i].y+=offset.y;
    }
}
- (void)setCursor:(NSPoint)p {
    _cursor=p;
    if (_showTrail && _toy) {
        if (_count<12) _count++;
        memmove(_points+1,_points,(size_t)(_count-1)*sizeof(NSPoint));
        _points[0]=p;
    } else _count=0;
    self.needsDisplay=YES;
}
- (void)setKind:(NSInteger)kind {
    if (_kind!=kind) { _kind=kind; _background=nil; }
}
- (void)viewDidChangeEffectiveAppearance {
    [super viewDidChangeEffectiveAppearance];
    _background=nil;
    self.needsDisplay=YES;
}
- (void)paint:(ImagePlane)f {
    _spriteRect=NSZeroRect;
    // A queued AppKit redraw must not outlive the engine's recycled buffer.
    @autoreleasepool {
        NSData *copy=[NSData dataWithBytes:f.pixels length:(NSUInteger)f.stride*f.pixelHeight];
        CGDataProviderRef source=CGDataProviderCreateWithCFData((__bridge CFDataRef)copy);
        CGColorSpaceRef rgbSpace=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
        CGImageRef image=CGImageCreate(f.pixelWidth,f.pixelHeight,8,32,f.stride,rgbSpace,
            kCGBitmapByteOrder32Little | kCGImageAlphaPremultipliedFirst,source,NULL,false,
            kCGRenderingIntentDefault);
        CGColorSpaceRelease(rgbSpace);
        CGDataProviderRelease(source);
        if (image) {
            _picture=[[NSImage alloc] initWithCGImage:image size:NSMakeSize(f.width,f.height)];
            CGImageRelease(image);
        } else _picture=nil;
    }
    self.needsDisplay=YES;
}
- (NSImage *)backdrop {
    NSSize sz=self.bounds.size;
    if (_background && NSEqualSizes(sz,_background.size)) return _background;
    BOOL dark=[[self.effectiveAppearance bestMatchFromAppearancesWithNames:
        @[NSAppearanceNameAqua,NSAppearanceNameDarkAqua]] isEqual:NSAppearanceNameDarkAqua];
    unsigned top[]={0xFFF2DF,0xFFEBDC,0xE9E6FF,0xDBF4F0};
    unsigned bottom[]={0xFBD6BB,0xFFCEB3,0xC9D4FF,0xB6DFE2};
    unsigned night[]={0x4C3734,0x593433,0x393858,0x254653};
    unsigned accent[]={0xF69C30,0xFD7941,0x8B6EEE,0x35ACAC};
    NSColor *a=rgb(dark ? night[_kind] : top[_kind],1);
    NSColor *b=rgb(dark ? 0x282634 : bottom[_kind],1);
    NSColor *spark=rgb(accent[_kind],.76);
    _background=[NSImage imageWithSize:sz flipped:YES drawingHandler:^BOOL(NSRect r){
        CGFloat w=r.size.width, h=r.size.height;
        [[NSBezierPath bezierPathWithRoundedRect:r xRadius:19 yRadius:19] addClip];
        NSGradient *g=[[NSGradient alloc] initWithStartingColor:a endingColor:b];
        [g drawInRect:r angle:80];
        [rgb(0xFFFFFF,dark?.045:.30) setFill];
        [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(-w*.22,h*.692,w*1.48,h*.69)] fill];
        [rgb(0xFFFFFF,dark?.06:.25) setFill];
        [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(w*.23,h*.75,w*1.3,h*.64)] fill];
        shine(w*.18,h*.34,8,spark); shine(w*.855,h*.45,5,spark);
        shine(w*.777,h*.248,9,rgb(0xFFFFFF,.86));
        shine(w*.087,h*.56,4,rgb(0xFFFFFF,.85));
        [rgb(0xFFFFFF,.6) setFill];
        for (NSInteger i=0;i<4;i++) {
            CGFloat x[]={.116,.823,.248,.906}, y[]={.41,.31,.195,.60};
            [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(w*x[i],h*y[i],4,4)] fill];
        }
        return YES;
    }];
    return _background;
}
// Desktop 3D poses already have a complete bitmap. Let Core Animation
// composite it directly instead of redrawing into a second backing store.
- (BOOL)wantsUpdateLayer {
    return !_stage && !_toy && [_picture.representations.firstObject isKindOfClass:NSBitmapImageRep.class];
}
- (void)updateLayer {
    NSBitmapImageRep *rep=(id)_picture.representations.firstObject;
    self.layer.contents=(__bridge id)rep.CGImage;
}
- (void)drawRect:(NSRect)dirty {
    // Only desktop panels need to erase old pixels. Clearing a composited
    // preview would also erase the parent background at its four corners.
    if (!_stage) CGContextClearRect(NSGraphicsContext.currentContext.CGContext,
        NSRectToCGRect(NSIntersectionRect(self.bounds,dirty)));
    NSRect r=self.bounds;
    if (_stage) {
        [[self backdrop] drawInRect:r fromRect:NSZeroRect operation:NSCompositingOperationSourceOver
                          fraction:1 respectFlipped:YES hints:nil];
        [[NSBezierPath bezierPathWithRoundedRect:r xRadius:19 yRadius:19] addClip];
    }
    if (_stage && !NSIsEmptyRect(_spriteRect)) r=_spriteRect;
    if (_picture) [_picture drawInRect:r fromRect:NSZeroRect operation:NSCompositingOperationSourceOver
        fraction:1 respectFlipped:YES hints:nil];
    if (!_toy) return;
    CGFloat side=_showTrail ? 22 : 28;
    if (_showTrail && _count>1) {
        for (NSInteger i=_count-1;i>0;i--) {
            NSPoint pt=_points[i];
            CGFloat radius=3.8*(1-i/13.0);
            [rgb(0xFF252B,.65*(1-i/12.0)) setFill];
            [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(pt.x-radius,pt.y-radius,radius*2,radius*2)] fill];
        }
    }
    NSSize sz=_toy.size;
    double scale=side/fmax(1,fmax(sz.width,sz.height));
    NSRect dst=NSMakeRect(_cursor.x-sz.width*scale*.5,_cursor.y-sz.height*scale*.5,sz.width*scale,sz.height*scale);
    [_toy drawInRect:dst fromRect:NSZeroRect operation:NSCompositingOperationSourceOver
            fraction:1 respectFlipped:YES hints:nil];
}
@end

@implementation PCOverlay
- (instancetype)init {
    self=[super initWithContentRect:NSMakeRect(0,0,64,64)
                         styleMask:NSWindowStyleMaskBorderless|NSWindowStyleMaskNonactivatingPanel
                           backing:NSBackingStoreBuffered defer:NO];
    if (self) {
        self.opaque=NO; self.backgroundColor=NSColor.clearColor;
        self.hasShadow=NO; self.ignoresMouseEvents=YES;
        self.hidesOnDeactivate=NO; self.excludedFromWindowsMenu=YES;
        self.releasedWhenClosed=NO; self.level=NSFloatingWindowLevel+1;
        self.animationBehavior=NSWindowAnimationBehaviorNone;
        self.collectionBehavior=NSWindowCollectionBehaviorCanJoinAllSpaces |
            NSWindowCollectionBehaviorFullScreenAuxiliary | NSWindowCollectionBehaviorIgnoresCycle |
            NSWindowCollectionBehaviorStationary;
        _canvas=[[PCCanvas alloc] initWithFrame:NSMakeRect(0,0,64,64)];
        _canvas.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;
        self.contentView=_canvas;
        [_canvas setAccessibilityElement:NO];
    }
    return self;
}
- (BOOL)canBecomeKeyWindow { return NO; }
- (BOOL)canBecomeMainWindow { return NO; }
// Transparent margins can extend beyond the visible screen. Constraining them
// would slide the animal away from its feet near a Dock or a second display.
- (NSRect)constrainFrameRect:(NSRect)r toScreen:(NSScreen *)screen { return r; }
- (void)displayAt:(NSRect)rect opacity:(double)opacity {
    if (!NSEqualRects(self.frame,rect)) [self setFrame:rect display:NO];
    if (fabs(self.alphaValue-opacity)>.002) self.alphaValue=opacity;
    if (!self.visible) [self orderFrontRegardless];
    [self displayIfNeeded];
}
@end
