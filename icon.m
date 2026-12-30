#import <AppKit/AppKit.h>

static NSColor *rgb(unsigned c) {
    return [NSColor colorWithSRGBRed:(c>>16)/255. green:((c>>8)&255)/255.
                               blue:(c&255)/255. alpha:1];
}
static void toe(CGFloat x, CGFloat y, CGFloat w, CGFloat h, CGFloat angle) {
    NSBezierPath *p=[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(-w/2,-h/2,w,h)];
    NSAffineTransform *t=[NSAffineTransform transform];
    [t translateXBy:x yBy:y];
    [t rotateByDegrees:angle];
    [p transformUsingAffineTransform:t];
    [p fill];
}
static void drawIcon(int n) {
    NSAffineTransform *scale=[NSAffineTransform transform];
    [scale scaleBy:n/512.];
    [scale concat];
    NSBezierPath *tile=[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(36,36,440,440) xRadius:102 yRadius:102];
    NSGradient *sun=[[NSGradient alloc] initWithColors:@[rgb(0xffc763),rgb(0xff893d),rgb(0xf45437)]];
    [sun drawInBezierPath:tile angle:-68];
    if (n>=64) {
        [[NSColor colorWithWhite:1 alpha:.28] setStroke];
        tile.lineWidth=3; [tile stroke];
    }
    NSColor *cream=rgb(0xfff9e9);
    [cream setFill];
    toe(135,285,55,78,29);
    toe(199,350,61,88,13);
    toe(282,353,61,88,-12);
    toe(350,300,55,77,-29);
    NSBezierPath *pad=[NSBezierPath bezierPath];
    [pad moveToPoint:NSMakePoint(161,183)];
    [pad curveToPoint:NSMakePoint(198,268) controlPoint1:NSMakePoint(147,213) controlPoint2:NSMakePoint(180,241)];
    [pad curveToPoint:NSMakePoint(283,270) controlPoint1:NSMakePoint(219,299) controlPoint2:NSMakePoint(258,303)];
    [pad curveToPoint:NSMakePoint(329,184) controlPoint1:NSMakePoint(308,238) controlPoint2:NSMakePoint(346,218)];
    [pad curveToPoint:NSMakePoint(241,166) controlPoint1:NSMakePoint(311,144) controlPoint2:NSMakePoint(271,169)];
    [pad curveToPoint:NSMakePoint(161,183) controlPoint1:NSMakePoint(210,165) controlPoint2:NSMakePoint(178,144)];
    [pad fill];
    NSBezierPath *arrow=[NSBezierPath bezierPath];
    [arrow moveToPoint:NSMakePoint(264,239)];
    for (NSValue *v in @[@(NSMakePoint(414,172)),@(NSMakePoint(355,159)),
                         @(NSMakePoint(396,106)),@(NSMakePoint(365,83)),
                         @(NSMakePoint(326,138)),@(NSMakePoint(296,88))])
        [arrow lineToPoint:v.pointValue];
    [arrow closePath];
    arrow.lineJoinStyle=NSLineJoinStyleRound;
    [cream setStroke]; arrow.lineWidth=n<48 ? 32 : 24; [arrow stroke];
    [rgb(0x292337) set]; arrow.lineWidth=6; [arrow stroke]; [arrow fill];
}
int main(void) {
    @autoreleasepool {
        for (int k=16;k<=512;k*=2) for (int scale=1;scale<=2;scale++) {
            if (k==64) continue;
            int n=k*scale;
            NSBitmapImageRep *rep=[[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:n pixelsHigh:n bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
            [NSGraphicsContext saveGraphicsState];
            NSGraphicsContext.currentContext=[NSGraphicsContext graphicsContextWithBitmapImageRep:rep];
            drawIcon(n);
            [NSGraphicsContext restoreGraphicsState];
            NSString *name=[NSString stringWithFormat:@"bin/App.iconset/icon_%dx%d%@.png",k,k,scale==2 ? @"@2x" : @""];
            if (![[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:name atomically:YES]) return 1;
        }
    }
    return 0;
}
