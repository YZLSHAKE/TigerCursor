#import "Controls.h"

NSColor *PCOrange(void) { return [NSColor colorWithSRGBRed:.97 green:.384 blue:.135 alpha:1]; }
BOOL PCDark(NSView *view) {
    return [[view.effectiveAppearance bestMatchFromAppearancesWithNames:
        @[NSAppearanceNameAqua,NSAppearanceNameDarkAqua]] isEqual:NSAppearanceNameDarkAqua];
}

@implementation PCPage
- (instancetype)initWithFrame:(NSRect)frame {
    if ((self=[super initWithFrame:frame])) self.clipsToBounds=YES;
    return self;
}
- (BOOL)isFlipped { return YES; }
- (void)drawRect:(NSRect)r {
    if (_paper) {
        [[NSColor colorWithWhite:PCDark(self)?.143:1 alpha:1] setFill];
        NSRectFill(NSIntersectionRect(self.bounds,r));
        [NSColor.separatorColor setFill];
        NSRectFillUsingOperation(NSMakeRect(0,0,1,self.bounds.size.height),NSCompositingOperationSourceOver);
    } else {
        [[NSColor colorWithWhite:PCDark(self)?.109:.974 alpha:1] setFill];
        NSRectFill(NSIntersectionRect(self.bounds,r));
    }
}
- (void)viewDidChangeEffectiveAppearance {
    [super viewDidChangeEffectiveAppearance];
    self.needsDisplay=YES;
}
@end

static NSDictionary *typeStyle(CGFloat size, NSFontWeight weight, NSColor *ink) {
    return @{NSFontAttributeName:[NSFont systemFontOfSize:size weight:weight],NSForegroundColorAttributeName:ink};
}

@implementation PCChoice {
    NSTrackingArea *_tracking;
    BOOL _hover;
}
- (BOOL)isFlipped { return YES; }
- (void)setPicked:(BOOL)pick {
    _picked=pick;
    self.needsDisplay=YES;
    [self setAccessibilityValue:@(pick)];
}
- (void)setArt:(NSImage *)art { _art=art; self.needsDisplay=YES; }
- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    if (_tracking) [self removeTrackingArea:_tracking];
    _tracking=[[NSTrackingArea alloc] initWithRect:NSZeroRect
        options:NSTrackingMouseEnteredAndExited|NSTrackingActiveInKeyWindow|NSTrackingInVisibleRect
        owner:self userInfo:nil];
    [self addTrackingArea:_tracking];
}
- (void)mouseEntered:(NSEvent *)e { _hover=YES; self.needsDisplay=YES; }
- (void)mouseExited:(NSEvent *)e { _hover=NO; self.needsDisplay=YES; }
- (void)resetCursorRects {
    [self addCursorRect:self.bounds cursor:self.enabled ? NSCursor.pointingHandCursor : NSCursor.arrowCursor];
}
- (void)drawRect:(NSRect)dirty {
    BOOL dark=PCDark(self), down=self.highlighted, hover=self.enabled && _hover;
    NSRect r=NSInsetRect(self.bounds,1,1);
    CGFloat w=NSWidth(self.bounds), h=NSHeight(self.bounds), y=down ? 1 : 0;
    BOOL nav=_style==PCNavigation, card=_style==PCGallery, primary=_style==PCPrimary;
    NSColor *accent=dark ? [NSColor colorWithSRGBRed:1 green:.60 blue:.31 alpha:1] :
        [NSColor colorWithSRGBRed:.79 green:.267 blue:.047 alpha:1];
    NSColor *fg=_picked ? accent : NSColor.labelColor;
    if (nav && !_picked && !hover) fg=NSColor.secondaryLabelColor;
    if (!self.enabled) fg=NSColor.disabledControlTextColor;
    NSColor *bg=[NSColor.labelColor colorWithAlphaComponent:dark?.055:.035];
    if (_style==PCQuiet) bg=[NSColor.labelColor colorWithAlphaComponent:.06];
    if (nav || _style==PCIcon) bg=NSColor.clearColor;
    if (hover) bg=[NSColor.labelColor colorWithAlphaComponent:.085];
    if (_picked) bg=[PCOrange() colorWithAlphaComponent:dark?.21:.097];
    if (primary) {
        bg=[NSColor colorWithSRGBRed:hover?.87:.81 green:hover?.30:.237 blue:.046 alpha:1];
        if (dark) bg=[NSColor colorWithSRGBRed:.80 green:.266 blue:.075 alpha:1];
        fg=NSColor.whiteColor;
    }
    if (down) bg=[bg blendedColorWithFraction:.13 ofColor:NSColor.blackColor];
    CGFloat radius=card ? 13 : (nav ? 9 : 11);
    NSBezierPath *box=[NSBezierPath bezierPathWithRoundedRect:r xRadius:radius yRadius:radius];
    [bg setFill]; [box fill];
    if (_picked && card) {
        box.lineWidth=1.7;
        [PCOrange() setStroke]; [box stroke];
    }
    if (self.window.firstResponder==self && self.window.keyWindow) {
        [NSColor.keyboardFocusIndicatorColor setStroke]; box.lineWidth=2; [box stroke];
    }
    CGFloat font=primary ? 15 : (nav ? 14 : (card ? (w<85 ? 11.5:12.5) : 13));
    NSFontWeight wt=_picked || nav || primary ? NSFontWeightSemibold : NSFontWeightMedium;
    NSString *title=self.title;
    CGFloat icon=0;
    if (_art) icon=card ? fmin(h-31,w-12) : (_style==PCIcon ? 18 : (primary ? 17 : 16));
    CGFloat gap=(_art && title.length && !card) ? 7:0;
    CGFloat occupied=card ? 0 : icon+gap;
    NSDictionary *attrs=typeStyle(font,wt,fg);
    NSSize ts=[title sizeWithAttributes:attrs];
    while (font>9 && ts.width+occupied>w-9) {
        font-=.5; attrs=typeStyle(font,wt,fg);
        ts=[title sizeWithAttributes:attrs];
    }
    if (ts.width+occupied>w-9 && title.length) {
        NSMutableParagraphStyle *paragraph=[[NSMutableParagraphStyle alloc] init];
        paragraph.lineBreakMode=NSLineBreakByTruncatingTail;
        attrs=@{NSFontAttributeName:attrs[NSFontAttributeName],
            NSForegroundColorAttributeName:fg,NSParagraphStyleAttributeName:paragraph};
        ts.width=MAX(1,w-occupied-9);
    }
    CGFloat x=round((w-ts.width-occupied)*.5);
    if (_art) {
        NSSize a=_art.size;
        CGFloat s=icon/fmax(1,fmax(a.width,a.height));
        NSPoint center=card ? NSMakePoint(w*.5,h*.5-10+y) : NSMakePoint(x+icon*.5,h*.5+y);
        NSRect dst=NSMakeRect(round(center.x-a.width*s*.5),round(center.y-a.height*s*.5),a.width*s,a.height*s);
        if (_art.template) {
            [NSGraphicsContext saveGraphicsState];
            CGContextRef cg=NSGraphicsContext.currentContext.CGContext;
            CGContextBeginTransparencyLayer(cg,NULL);
            [_art drawInRect:dst fromRect:NSZeroRect operation:NSCompositingOperationSourceOver
                    fraction:1 respectFlipped:YES hints:nil];
            [fg setFill]; NSRectFillUsingOperation(NSInsetRect(dst,-1,-1),NSCompositingOperationSourceIn);
            CGContextEndTransparencyLayer(cg);
            [NSGraphicsContext restoreGraphicsState];
        } else {
            [_art drawInRect:dst fromRect:NSZeroRect operation:NSCompositingOperationSourceOver
                    fraction:1 respectFlipped:YES hints:@{NSImageHintInterpolation:@(NSImageInterpolationHigh)}];
        }
    }
    if (title.length) {
        CGFloat ty=card ? h-16-ts.height*.5 : (h-ts.height)*.5;
        [title drawInRect:NSMakeRect(x+occupied,round(ty+y),ceil(ts.width)+1,ceil(ts.height)+2)
             withAttributes:attrs];
    }
    if (card && _styled) {
        [NSColor.systemGreenColor setFill];
        [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(8,8,7,7)] fill];
    }
    if (card && _picked) {
        [PCOrange() setFill];
        [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(w-20,6,14,14)] fill];
        NSBezierPath *check=[NSBezierPath bezierPath];
        [check moveToPoint:NSMakePoint(w-16.5,13)];
        [check lineToPoint:NSMakePoint(w-14,15.5)];
        [check lineToPoint:NSMakePoint(w-9.5,10.5)];
        check.lineWidth=1.7;
        check.lineCapStyle=NSLineCapStyleRound;
        [NSColor.whiteColor setStroke]; [check stroke];
    }
}
@end

NSTextField *PCLabel(NSView *parent, NSRect rect, NSString *text, CGFloat size, NSFontWeight weight) {
    NSTextField *label=[NSTextField labelWithString:text ?: @""];
    label.frame=rect;
    label.font=[NSFont systemFontOfSize:size weight:weight];
    label.lineBreakMode=NSLineBreakByTruncatingTail;
    label.maximumNumberOfLines=1;
    [parent addSubview:label];
    return label;
}
PCChoice *PCButton(NSView *parent, NSRect rect, NSString *text, PCStyle style, id target, SEL sel, NSInteger tag) {
    PCChoice *b=[[PCChoice alloc] initWithFrame:rect];
    b.style=style;
    b.title=text ?: @"";
    b.tag=tag;
    b.bordered=NO;
    b.target=target;
    b.action=sel;
    b.focusRingType=NSFocusRingTypeNone;
    b.accessibilityLabel=text;
    [b setButtonType:NSButtonTypeMomentaryChange];
    [parent addSubview:b];
    return b;
}
void PCLine(NSView *parent, CGFloat x, CGFloat y, CGFloat width) {
    NSBox *b=[[NSBox alloc] initWithFrame:NSMakeRect(x,y,width,1)];
    b.boxType=NSBoxSeparator;
    [parent addSubview:b];
}
