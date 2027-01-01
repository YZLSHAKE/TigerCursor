#import "Studio.h"
#import "TigerMesh.h"
#import "Fish.h"
#import "Update.h"

static NSImage *fishImage(void) {
    return [NSImage imageWithSize:NSMakeSize(30,30) flipped:NO drawingHandler:^BOOL(NSRect rect) {
        NSBezierPath *p=[NSBezierPath bezierPath];
        [p moveToPoint:NSMakePoint(5,25)];
        [p curveToPoint:NSMakePoint(20,12) controlPoint1:NSMakePoint(14,27) controlPoint2:NSMakePoint(20,21)];
        [p lineToPoint:NSMakePoint(26,12)];
        [p lineToPoint:NSMakePoint(22,8)];
        [p lineToPoint:NSMakePoint(18,4)];
        [p lineToPoint:NSMakePoint(18,10)];
        [p curveToPoint:NSMakePoint(5,25) controlPoint1:NSMakePoint(9,10) controlPoint2:NSMakePoint(3,17)];
        [p closePath];
        [[NSColor colorWithSRGBRed:1 green:.74 blue:.30 alpha:1] setFill]; [p fill];
        [[NSColor colorWithSRGBRed:.27 green:.14 blue:.09 alpha:1] set];
        p.lineJoinStyle=NSLineJoinStyleRound; p.lineWidth=1.6; [p stroke];
        [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(8,19,3,3)] fill];
        [NSBezierPath strokeLineFromPoint:NSMakePoint(12,14) toPoint:NSMakePoint(16,18)];
        return YES;
    }];
}
static NSImage *pawImage(void) {
    return [NSImage imageWithSize:NSMakeSize(30,30) flipped:NO drawingHandler:^BOOL(NSRect rect) {
        NSAffineTransform *xf=[NSAffineTransform transform];
        [xf translateXBy:15 yBy:15]; [xf rotateByDegrees:42]; [xf translateXBy:-15 yBy:-15];
        [xf concat];
        NSColor *outline=[NSColor colorWithSRGBRed:.27 green:.15 blue:.12 alpha:1];
        NSColor *fur=[NSColor colorWithSRGBRed:1 green:.95 blue:.88 alpha:1];
        NSColor *pad=[NSColor colorWithSRGBRed:1 green:.60 blue:.67 alpha:1];
        NSBezierPath *body=[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(6.5,5.5,17,15.5)];
        [fur setFill]; [body fill]; [outline setStroke]; body.lineWidth=1.6; [body stroke];
        NSRect toes[]={NSMakeRect(5.2,17.8,5.8,7.2),NSMakeRect(12.1,20.2,5.8,7.4),NSMakeRect(19.0,17.8,5.8,7.2)};
        for (int i=0;i<3;i++) {
            NSBezierPath *t=[NSBezierPath bezierPathWithOvalInRect:toes[i]];
            [fur setFill]; [t fill]; [outline setStroke]; t.lineWidth=1.5; [t stroke];
            NSBezierPath *tp=[NSBezierPath bezierPathWithOvalInRect:NSInsetRect(toes[i],1.5,1.8)];
            [pad setFill]; [tp fill];
        }
        NSBezierPath *mainPad=[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(10,8.2,10,8.4)];
        [pad setFill]; [mainPad fill];
        return YES;
    }];
}
static NSImage *carrotImage(void) {
    return [NSImage imageWithSize:NSMakeSize(30,30) flipped:NO drawingHandler:^BOOL(NSRect rect) {
        NSColor *outline=[NSColor colorWithSRGBRed:.29 green:.16 blue:.08 alpha:1];
        // Leafy green crown at bottom-right
        NSBezierPath *leaf=[NSBezierPath bezierPath];
        [leaf moveToPoint:NSMakePoint(18,11)];
        [leaf curveToPoint:NSMakePoint(27,10) controlPoint1:NSMakePoint(22,14) controlPoint2:NSMakePoint(26,13)];
        [leaf curveToPoint:NSMakePoint(21,7.5) controlPoint1:NSMakePoint(25,8) controlPoint2:NSMakePoint(23,7.5)];
        [leaf curveToPoint:NSMakePoint(25,3.5) controlPoint1:NSMakePoint(25,6) controlPoint2:NSMakePoint(27,4.5)];
        [leaf curveToPoint:NSMakePoint(18.5,8.5) controlPoint1:NSMakePoint(22,3) controlPoint2:NSMakePoint(20,5.5)];
        [leaf curveToPoint:NSMakePoint(19.5,2.5) controlPoint1:NSMakePoint(18,5) controlPoint2:NSMakePoint(17.5,3)];
        [leaf curveToPoint:NSMakePoint(16,9.5) controlPoint1:NSMakePoint(16.5,4.5) controlPoint2:NSMakePoint(15.5,7)];
        [leaf closePath];
        [[NSColor colorWithSRGBRed:.30 green:.76 blue:.34 alpha:1] setFill]; [leaf fill];
        [outline setStroke]; leaf.lineWidth=1.4; leaf.lineJoinStyle=NSLineJoinStyleRound; [leaf stroke];
        // Tapered orange carrot pointing sharply to top-left (5, 25)
        NSBezierPath *body=[NSBezierPath bezierPath];
        [body moveToPoint:NSMakePoint(4.5,25.5)];
        [body curveToPoint:NSMakePoint(19.5,14.5) controlPoint1:NSMakePoint(10,23.5) controlPoint2:NSMakePoint(16.5,19.5)];
        [body curveToPoint:NSMakePoint(14.5,8.5) controlPoint1:NSMakePoint(21.5,11.5) controlPoint2:NSMakePoint(18,7.5)];
        [body curveToPoint:NSMakePoint(4.5,25.5) controlPoint1:NSMakePoint(10.5,12) controlPoint2:NSMakePoint(6.5,19)];
        [body closePath];
        [[NSColor colorWithSRGBRed:.98 green:.50 blue:.16 alpha:1] setFill]; [body fill];
        [outline setStroke]; body.lineWidth=1.55; body.lineJoinStyle=NSLineJoinStyleRound; [body stroke];
        [[NSColor colorWithSRGBRed:.82 green:.33 blue:.08 alpha:.85] setStroke];
        [NSBezierPath strokeLineFromPoint:NSMakePoint(10,19.5) toPoint:NSMakePoint(12.5,21.5)];
        [NSBezierPath strokeLineFromPoint:NSMakePoint(13.5,14.5) toPoint:NSMakePoint(16.5,17)];
        return YES;
    }];
}
static NSImage *yarnImage(void) {
    return [NSImage imageWithSize:NSMakeSize(30,30) flipped:NO drawingHandler:^BOOL(NSRect rect) {
        NSColor *outline=[NSColor colorWithSRGBRed:.35 green:.12 blue:.16 alpha:1];
        // Trailing yarn thread leading to top-left tip (5, 25)
        NSBezierPath *tail=[NSBezierPath bezierPath];
        [tail moveToPoint:NSMakePoint(5,25)];
        [tail curveToPoint:NSMakePoint(13.5,19.5) controlPoint1:NSMakePoint(6.5,20.5) controlPoint2:NSMakePoint(10,21.5)];
        [outline setStroke]; tail.lineWidth=2.6; tail.lineCapStyle=NSLineCapStyleRound; [tail stroke];
        [[NSColor colorWithSRGBRed:.95 green:.37 blue:.44 alpha:1] setStroke]; tail.lineWidth=1.4; [tail stroke];
        // Round wool ball
        NSBezierPath *ball=[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(8.5,4.5,18,18)];
        [[NSColor colorWithSRGBRed:.95 green:.37 blue:.44 alpha:1] setFill]; [ball fill];
        [NSGraphicsContext saveGraphicsState];
        [ball addClip];
        [[NSColor colorWithSRGBRed:1 green:.62 blue:.66 alpha:.85] setStroke];
        for (int i=0;i<3;i++) {
            NSBezierPath *arc=[NSBezierPath bezierPath];
            arc.lineWidth=1.5;
            [arc moveToPoint:NSMakePoint(7,9+i*5)];
            [arc curveToPoint:NSMakePoint(27,13+i*4) controlPoint1:NSMakePoint(14,6+i*5) controlPoint2:NSMakePoint(21,17+i*3)];
            [arc stroke];
        }
        [[NSColor colorWithSRGBRed:.72 green:.20 blue:.28 alpha:.7] setStroke];
        for (int i=0;i<2;i++) {
            NSBezierPath *arc=[NSBezierPath bezierPath];
            arc.lineWidth=1.4;
            [arc moveToPoint:NSMakePoint(12+i*6,3)];
            [arc curveToPoint:NSMakePoint(18+i*5,23) controlPoint1:NSMakePoint(19+i*4,10) controlPoint2:NSMakePoint(12+i*4,17)];
            [arc stroke];
        }
        [NSGraphicsContext restoreGraphicsState];
        [outline setStroke]; ball.lineWidth=1.6; [ball stroke];
        return YES;
    }];
}
static NSImage *boneImage(void) {
    return [NSImage imageWithSize:NSMakeSize(30,30) flipped:NO drawingHandler:^BOOL(NSRect rect) {
        NSAffineTransform *xf=[NSAffineTransform transform];
        [xf translateXBy:15 yBy:15]; [xf rotateByDegrees:-45]; [xf translateXBy:-15 yBy:-15];
        [xf concat];
        NSColor *outline=[NSColor colorWithSRGBRed:.34 green:.22 blue:.14 alpha:1];
        NSColor *ivory=[NSColor colorWithSRGBRed:1 green:.97 blue:.91 alpha:1];
        NSBezierPath *p=[NSBezierPath bezierPath];
        [p appendBezierPathWithOvalInRect:NSMakeRect(4.5,14.5,7.2,7.2)];
        [p appendBezierPathWithOvalInRect:NSMakeRect(4.5,8.3,7.2,7.2)];
        [p appendBezierPathWithOvalInRect:NSMakeRect(18.3,14.5,7.2,7.2)];
        [p appendBezierPathWithOvalInRect:NSMakeRect(18.3,8.3,7.2,7.2)];
        [p appendBezierPathWithRect:NSMakeRect(8.2,11.6,13.6,6.8)];
        [outline setStroke]; p.lineWidth=3.0; p.lineJoinStyle=NSLineJoinStyleRound; [p stroke];
        [ivory setFill]; [p fill];
        [[NSColor colorWithSRGBRed:.94 green:.86 blue:.75 alpha:1] setFill];
        [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(9.5,12.2,11,2.2) xRadius:1 yRadius:1] fill];
        return YES;
    }];
}
static NSArray<NSImage *> *builtInPointers(void) {
    return @[fishImage(),pawImage(),carrotImage(),yarnImage(),boneImage()];
}
static NSArray<NSString *> *pointerKeys(void) {
    return @[@"system",@"fish",@"paw",@"carrot",@"yarn",@"bone",@"custom"];
}

// Synthetic pointer traces do not move the user's actual mouse.
static BOOL checkFollow(Class cls) {
    PCTiger *sample=[cls new];
    sample.smart=YES;
    CGFloat (^at)(double,CGFloat,BOOL)=^CGFloat(double t,CGFloat x,BOOL dragging){
        [sample step:100+t point:NSMakePoint(x,t==0 ? 300 : 264) bounds:NSMakeRect(0,0,980,660)
            reset:t==0 buttons:0 scroll:0 drag:dragging size:1 reduced:NO];
        return NSMidX(sample.rect);
    };
    CGFloat start=at(0,220,NO);
    if (at(.1,246,NO)!=start || at(.5,740,NO)!=start || at(.7,230,NO)!=start) return NO;
    if (at(.9,770,YES)!=start || at(2,770,YES)!=start) return NO;
    double first=0,peak=0,base=NSMidY(sample.rect);
    for (int i=0;i<=100;i++) {
        CGFloat x=at(2.1+.02*i,680+MIN(i,80),NO);
        peak=fmax(peak,NSMidY(sample.rect)-base);
        if (!first && x!=start) first=.02*i;
    }
    CGFloat settled=at(4.2,760,NO);
    if (settled<660 || settled>715 || at(4.4,765,NO)!=settled) return NO;
    sample.smart=NO;
    BOOL cat=[PCTiger.catCoats containsObject:cls];
    if (cat && (peak<52 || NSMidY(sample.rect)>base+4)) return NO;
    if (!cat && peak>12) return NO;
    CGFloat instant=at(4.5,settled-150,NO);
    printf("%s delay %.2fs, stopped at %.0f, close follow %.0f\n",NSStringFromClass(cls).UTF8String,first,settled,instant);
    if (!(first>=.34 && first<=(cat?.91:.82) && instant<settled)) return NO;
    if (cat) {
        for(int i=0;i<60;i++) {
            [sample step:105+i/60. point:NSMakePoint(i?870:180,300) bounds:NSMakeRect(0,0,980,660)
                reset:!i buttons:0 scroll:0 drag:NO size:1 reduced:YES];
            if (NSMidY(sample.rect)>base+4) return NO;
        }
    }
    return YES;
}

@interface TigerApp : NSObject <NSApplicationDelegate, StudioHost>
@end
@implementation TigerApp {
    PCTiger *pet;
    NSPanel *panel;
    Studio *console;
    NSMenu *sizes,*outlines,*shadows,*actions,*pointersMenu;
    NSImageView *view;
    NSStatusItem *status;
    NSMenuItem *pauseItem,*launchItem;
    NSArray<NSImage *> *pointerArt;
    NSImage *customPointer;
    PCUpdates *updates;
    NSTimer *timer;
    CADisplayLink *displayLink;
    double lastTick;
    double outlineWidth,shadowStrength;
    NSInteger size,wheel,pointerMode;
    NSUInteger down,pendingButtons;
    NSPoint last,dragOrigin;
    NSRect display;
    BOOL paused,sleeping,inactive,reset,drag;
    id monitor,localMonitor;
}
- (void)rate:(NSInteger)hz {
    if (hz==60) {
        if (displayLink) return;
        [timer invalidate]; timer=nil;
        displayLink=[panel displayLinkWithTarget:self selector:@selector(tick:)];
        displayLink.preferredFrameRateRange=CAFrameRateRangeMake(30,60,60);
        [displayLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
        return;
    }
    [displayLink invalidate]; displayLink=nil;
    if (timer && fabs(timer.timeInterval-1./hz)<.0001) return;
    [timer invalidate];
    timer=[NSTimer timerWithTimeInterval:1./hz target:self selector:@selector(tick:) userInfo:nil repeats:YES];
    timer.tolerance=.08/hz;
    [NSRunLoop.mainRunLoop addTimer:timer forMode:NSRunLoopCommonModes];
}
- (void)tick:(id)sender {
    NSPoint mouse=NSEvent.mouseLocation;
    if (console.visible && !console.miniaturized && NSPointInRect(mouse,console.frame)) {
        if (panel.visible) [panel orderOut:nil];
        [self rate:12]; reset=YES; wheel=0; drag=NO;
        return;
    }
    NSScreen *screen=nil;
    for (NSScreen *s in NSScreen.screens) if (NSPointInRect(mouse,s.frame)) { screen=s; break; }
    if (!screen) return;
    if (!NSEqualRects(display,screen.frame)) { display=screen.frame; reset=YES; }
    NSPoint local=NSMakePoint(mouse.x-NSMinX(display),NSMaxY(display)-mouse.y);
    NSUInteger pressed=NSEvent.pressedMouseButtons&7;
    double now=CACurrentMediaTime();
    NSUInteger edgeClick=pressed&~down;
    NSUInteger clicked=edgeClick|pendingButtons;
    pendingButtons=0;
    if (clicked&1) dragOrigin=mouse;
    if (!(pressed&1)) drag=NO;
    else if (!drag && hypot(mouse.x-dragOrigin.x,mouse.y-dragOrigin.y)>=10.0) drag=YES;
    BOOL input=!NSEqualPoints(last,mouse) || pressed!=down || clicked || wheel;
    if (input || reset) lastTick=now;
    BOOL idle=[pet step:now point:local bounds:display reset:reset
                buttons:clicked scroll:wheel drag:drag size:size
                reduced:NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion];
    reset=NO; wheel=0; last=mouse; down=pressed|clicked;
    if (view.image!=pet.picture) view.image=pet.picture;
    if (!NSEqualRects(panel.frame,pet.rect)) [panel setFrame:pet.rect display:NO];
    if (!panel.visible) [panel orderFrontRegardless];
    [self rate:idle && now-lastTick>.24 ? (pet.idleGesture || pet.tailSway ? 21 : 12) : 60];
}
- (void)syncPointerMenu {
    for (NSMenuItem *item in pointersMenu.itemArray) {
        if (item.action!=@selector(choosePointer:)) continue;
        if (item.tag==6) item.enabled=customPointer!=nil;
        item.state=item.tag==pointerMode ? NSControlStateValueOn : NSControlStateValueOff;
    }
}
- (void)refresh {
    BOOL run=!paused && !sleeping && !inactive;
    if (run && pointerMode>=1 && pointerMode<=5) {
        if (!customArrow(pointerArt[pointerMode-1],CGPointMake(6,6))) pointerMode=0;
    } else if (run && pointerMode==6 && customPointer) {
        if (!customArrow(customPointer,CGPointMake(4,4))) pointerMode=0;
    } else {
        customArrow(nil,CGPointZero);
    }
    [self syncPointerMenu];
    [console syncSize:size outlineWidth:outlineWidth shadowStrength:shadowStrength paused:paused pointerMode:pointerMode customPointer:customPointer companion:pet];
    if (!run) {
        [timer invalidate]; timer=nil;
        [displayLink invalidate]; displayLink=nil;
        [panel orderOut:nil];
        return;
    }
    reset=YES; drag=NO; down=0; wheel=0;
    [self tick:nil];
}
- (void)workspace:(NSNotification *)note {
    if ([note.name isEqual:NSWorkspaceWillSleepNotification] ||
        [note.name isEqual:NSWorkspaceScreensDidSleepNotification]) sleeping=YES;
    if ([note.name isEqual:NSWorkspaceDidWakeNotification] ||
        [note.name isEqual:NSWorkspaceScreensDidWakeNotification]) sleeping=NO;
    if ([note.name isEqual:NSWorkspaceSessionDidResignActiveNotification]) inactive=YES;
    if ([note.name isEqual:NSWorkspaceSessionDidBecomeActiveNotification]) inactive=NO;
    [self refresh];
}
- (void)pause:(id)sender {
    paused=!paused;
    pauseItem.title=paused ? @"恢复陪伴" : @"暂停陪伴";
    [self refresh];
}
- (void)selectPointerMode:(NSInteger)mode {
    if (mode<0 || mode>6) mode=0;
    if (mode==6 && !customPointer) mode=0;
    pointerMode=mode;
    [self refresh];
    if (![NSProcessInfo.processInfo.arguments containsObject:@"--self-test"]) {
        [NSUserDefaults.standardUserDefaults setObject:pointerKeys()[pointerMode] forKey:@"PointerKey"];
        [NSUserDefaults.standardUserDefaults setBool:pointerMode==1 forKey:@"Fish"];
    }
}
- (void)choosePointer:(NSMenuItem *)item {
    [self selectPointerMode:item.tag];
}
- (void)reloadCustomPointer {
    customPointer=[PCTiger customPointerImage];
    if (pointerMode==6 && !customPointer) pointerMode=0;
    [self refresh];
}
- (void)companionCatalogChanged {
    [self refresh];
}
- (void)importCompanionMenu:(id)sender {
    [self showConsole:nil];
    [console importCompanionSheet];
}
- (void)importPointerMenu:(id)sender {
    [self showConsole:nil];
    [console importPointerSheet];
}
- (void)resize:(NSMenuItem *)item {
    size=MAX(0,MIN(2,item.tag));
    for (NSMenuItem *other in item.menu.itemArray) other.state=other==item;
    if (![NSProcessInfo.processInfo.arguments containsObject:@"--self-test"])
        [NSUserDefaults.standardUserDefaults setInteger:size forKey:@"TigerSize"];
    [self refresh];
}
- (void)act:(NSMenuItem *)item {
    if (paused) [self pause:nil];
    if (console.visible) [console preview:item.tag];
    [pet performGesture:item.tag at:CACurrentMediaTime()];
    if (!paused && !sleeping && !inactive) [self rate:60];
}
- (void)selectSize:(NSInteger)index {
    index=MAX(0,MIN(2,index));
    [self resize:[sizes itemAtIndex:index]];
}
- (void)chooseOutline:(NSMenuItem *)item {
    static const double presets[]={0.0, 0.25, 0.50, 1.0};
    NSInteger idx=MAX(0,MIN(3,item.tag));
    [self selectOutlineWidth:presets[idx] liveOnly:NO];
}
- (void)syncOutlineMenu {
    static const double presets[]={0.0, 0.25, 0.50, 1.0};
    for (NSMenuItem *m in outlines.itemArray) {
        NSInteger idx=MAX(0,MIN(3,m.tag));
        m.state=fabs(outlineWidth-presets[idx])<0.06 ? NSControlStateValueOn : NSControlStateValueOff;
    }
}
- (void)selectOutlineWidth:(double)width liveOnly:(BOOL)liveOnly {
    outlineWidth=fmax(0.0,fmin(1.0,width));
    TigerSetOutlineWidth(outlineWidth);
    [self syncOutlineMenu];
    if (![NSProcessInfo.processInfo.arguments containsObject:@"--self-test"])
        [NSUserDefaults.standardUserDefaults setDouble:outlineWidth forKey:@"TigerOutlineWidth"];
    if (!paused && !sleeping && !inactive && panel.visible) [self tick:nil];
    if (!liveOnly) {
        [console syncSize:size outlineWidth:outlineWidth shadowStrength:shadowStrength paused:paused pointerMode:pointerMode customPointer:customPointer companion:pet];
    }
}
- (void)chooseShadow:(NSMenuItem *)item {
    static const double presets[]={0.0, 0.35, 0.65, 1.0};
    NSInteger idx=MAX(0,MIN(3,item.tag));
    [self selectShadowStrength:presets[idx] liveOnly:NO];
}
- (void)syncShadowMenu {
    static const double presets[]={0.0, 0.35, 0.65, 1.0};
    for (NSMenuItem *m in shadows.itemArray) {
        NSInteger idx=MAX(0,MIN(3,m.tag));
        m.state=fabs(shadowStrength-presets[idx])<0.06 ? NSControlStateValueOn : NSControlStateValueOff;
    }
}
- (void)selectShadowStrength:(double)strength liveOnly:(BOOL)liveOnly {
    shadowStrength=fmax(0.0,fmin(1.0,strength));
    TigerSetShadowStrength(shadowStrength);
    [self syncShadowMenu];
    if (![NSProcessInfo.processInfo.arguments containsObject:@"--self-test"])
        [NSUserDefaults.standardUserDefaults setDouble:shadowStrength forKey:@"TigerShadowStrength"];
    if (!paused && !sleeping && !inactive && panel.visible) [self tick:nil];
    if (!liveOnly) {
        [console syncSize:size outlineWidth:outlineWidth shadowStrength:shadowStrength paused:paused pointerMode:pointerMode customPointer:customPointer companion:pet];
    }
}
- (void)selectCompanionID:(NSString *)companionID {
    BOOL smart=pet.smart;
    pet=[PCTiger companionWithID:companionID];
    pet.smart=smart;
    NSArray *names=[pet.class actionNames];
    for (NSMenuItem *item in actions.itemArray) item.title=names[item.tag-12];
    if (![NSProcessInfo.processInfo.arguments containsObject:@"--self-test"]) {
        [NSUserDefaults.standardUserDefaults setObject:pet.companionID forKey:@"Companion"];
        if ([PCTiger.catCoats containsObject:pet.class])
            [NSUserDefaults.standardUserDefaults setObject:NSStringFromClass(pet.class) forKey:@"CatCoat"];
        if ([PCTiger.bunnyCoats containsObject:pet.class])
            [NSUserDefaults.standardUserDefaults setObject:NSStringFromClass(pet.class) forKey:@"BunnyCoat"];
    }
    [self refresh];
}
- (BOOL)smartFollow { return pet.smart; }
- (void)setSmartFollow:(BOOL)smart {
    pet.smart=smart;
    if (![NSProcessInfo.processInfo.arguments containsObject:@"--self-test"])
        [NSUserDefaults.standardUserDefaults setBool:smart forKey:@"SmartFollow"];
    [self refresh];
}
- (NSString *)launchAgentPath {
    if ([NSProcessInfo.processInfo.arguments containsObject:@"--self-test"]) {
        return [NSTemporaryDirectory() stringByAppendingPathComponent:
            [NSString stringWithFormat:@"TigerCursor-SelfTest-%d-launch.plist",getpid()]];
    }
    NSString *lib=NSSearchPathForDirectoriesInDomains(NSLibraryDirectory,NSUserDomainMask,YES).firstObject;
    return [[lib stringByAppendingPathComponent:@"LaunchAgents"]
        stringByAppendingPathComponent:@"local.pawcursor.tiger.plist"];
}
- (BOOL)launchAtLogin {
    return [NSFileManager.defaultManager fileExistsAtPath:[self launchAgentPath]];
}
- (void)syncLaunchMenu {
    launchItem.state=self.launchAtLogin ? NSControlStateValueOn : NSControlStateValueOff;
}
- (void)setLaunchAtLogin:(BOOL)enabled {
    BOOL selfTest=[NSProcessInfo.processInfo.arguments containsObject:@"--self-test"];
    NSFileManager *fm=NSFileManager.defaultManager;
    NSString *plistPath=[self launchAgentPath];
    if (!enabled) {
        [fm removeItemAtPath:plistPath error:nil];
        [self syncLaunchMenu];
        return;
    }
    NSString *execPath=NSBundle.mainBundle.executablePath;
    if ([execPath hasPrefix:@"/Volumes/"]) {
        NSString *installed=@"/Applications/TigerCursor.app/Contents/MacOS/TigerCursor";
        if ([fm isExecutableFileAtPath:installed]) {
            execPath=installed;
        } else if (!selfTest) {
            NSAlert *alert=[NSAlert new];
            alert.messageText=@"请先将 TigerCursor 拖入「应用程序」";
            alert.informativeText=@"当前正从磁盘映像（DMG）运行，无法直接开启开机自启动。请先将 TigerCursor.app 复制到「应用程序」文件夹后再开启。";
            [alert addButtonWithTitle:@"好"];
            [alert runModal];
            [self syncLaunchMenu];
            return;
        }
    }
    if (!execPath.length) return;
    [fm createDirectoryAtPath:plistPath.stringByDeletingLastPathComponent
        withIntermediateDirectories:YES attributes:nil error:nil];
    NSDictionary *agent=@{
        @"Label":@"local.pawcursor.tiger",
        @"ProgramArguments":@[execPath,@"--autostart"],
        @"RunAtLoad":@YES,
        @"ProcessType":@"Interactive",
        @"LimitLoadToSessionType":@[@"Aqua"]
    };
    NSData *data=[NSPropertyListSerialization dataWithPropertyList:agent
        format:NSPropertyListXMLFormat_v1_0 options:0 error:nil];
    if (data) [data writeToFile:plistPath atomically:YES];
    [self syncLaunchMenu];
}
- (void)toggleLaunchAtLogin:(id)sender {
    self.launchAtLogin=!self.launchAtLogin;
    if (console) [console syncSize:size outlineWidth:outlineWidth shadowStrength:shadowStrength
                            paused:paused pointerMode:pointerMode customPointer:customPointer companion:pet];
}
- (void)enableAndClose {
    if (paused) [self pause:nil];
    [console performClose:nil];
}
- (void)showConsole:(id)sender {
    if (!console) {
        console=[[Studio alloc] initWithHost:self actions:actions pointers:pointerArt];
        [console syncSize:size outlineWidth:outlineWidth shadowStrength:shadowStrength paused:paused pointerMode:pointerMode customPointer:customPointer companion:pet];
    }
    [NSApp activate];
    [console makeKeyAndOrderFront:nil];
}
- (BOOL)applicationShouldHandleReopen:(NSApplication *)app hasVisibleWindows:(BOOL)visible {
    [self showConsole:nil];
    return NO;
}
- (void)about:(id)sender {
    NSString *intro=[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleGetInfoString"];
    NSMutableParagraphStyle *style=[NSMutableParagraphStyle new];
    style.alignment=NSTextAlignmentCenter;
    NSAttributedString *credits=[[NSAttributedString alloc] initWithString:intro
        attributes:@{NSParagraphStyleAttributeName:style, NSForegroundColorAttributeName:NSColor.labelColor,
                     NSFontAttributeName:[NSFont systemFontOfSize:12]}];
    [NSApp activate];
    [NSApp orderFrontStandardAboutPanelWithOptions:@{NSAboutPanelOptionCredits:credits}];
}
- (void)check:(id)sender { [updates check]; }
- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    BOOL selfTest=[NSProcessInfo.processInfo.arguments containsObject:@"--self-test"];
    if (selfTest) [PCTiger useTemporaryStorageForTest];
    NSUserDefaults *prefs=NSUserDefaults.standardUserDefaults;
    [prefs registerDefaults:@{@"TigerSize":@1,@"TigerOutlineWidth":@0.35,@"TigerShadowStrength":@0.65,@"Fish":@YES,@"SmartFollow":@YES}];
    size=[prefs integerForKey:@"TigerSize"];
    if (size<0 || size>2) size=1;
    outlineWidth=[prefs doubleForKey:@"TigerOutlineWidth"];
    if (outlineWidth<0.0 || outlineWidth>1.0) outlineWidth=0.35;
    TigerSetOutlineWidth(outlineWidth);
    shadowStrength=[prefs doubleForKey:@"TigerShadowStrength"];
    if (shadowStrength<0.0 || shadowStrength>1.0) shadowStrength=0.65;
    TigerSetShadowStrength(shadowStrength);
    pointerArt=builtInPointers();
    customPointer=[PCTiger customPointerImage];
    NSString *savedPointer=[prefs stringForKey:@"PointerKey"];
    if (savedPointer) {
        NSUInteger idx=[pointerKeys() indexOfObject:savedPointer];
        pointerMode=idx==NSNotFound ? 0 : (NSInteger)idx;
    } else if ([prefs objectForKey:@"PointerMode"]) {
        NSInteger legacy=[prefs integerForKey:@"PointerMode"];
        pointerMode=legacy==2 ? 6 : legacy==1 ? 1 : 0;
    } else {
        pointerMode=[prefs boolForKey:@"Fish"] ? 1 : 0;
    }
    if (pointerMode<0 || pointerMode>6 || (pointerMode==6 && !customPointer)) pointerMode=0;
    pet=selfTest ? [PCTiger new] : [PCTiger companionWithID:[prefs stringForKey:@"Companion"]];
    updates=[PCUpdates new];
    pet.smart=[prefs boolForKey:@"SmartFollow"];
    panel=[[NSPanel alloc] initWithContentRect:NSMakeRect(0,0,58,58)
        styleMask:NSWindowStyleMaskBorderless|NSWindowStyleMaskNonactivatingPanel
        backing:NSBackingStoreBuffered defer:NO];
    panel.backgroundColor=NSColor.clearColor; panel.opaque=NO; panel.hasShadow=NO;
    panel.ignoresMouseEvents=YES; panel.hidesOnDeactivate=NO; panel.level=NSFloatingWindowLevel+1;
    panel.collectionBehavior=NSWindowCollectionBehaviorCanJoinAllSpaces|NSWindowCollectionBehaviorFullScreenAuxiliary|NSWindowCollectionBehaviorIgnoresCycle;
    view=[[NSImageView alloc] initWithFrame:panel.contentView.bounds];
    view.imageScaling=NSImageScaleProportionallyUpOrDown;
    panel.contentView=view;
    status=[NSStatusBar.systemStatusBar statusItemWithLength:NSSquareStatusItemLength];
    status.button.image=[NSImage imageWithSystemSymbolName:@"pawprint.fill" accessibilityDescription:@"TigerCursor"];
    NSMenu *menu=[NSMenu new];
    status.button.toolTip=@"TigerCursor · 桌面伙伴";
    [menu addItemWithTitle:@"打开控制台…" action:@selector(showConsole:) keyEquivalent:@""];
    [menu addItem:NSMenuItem.separatorItem];
    sizes=[NSMenu new]; outlines=[NSMenu new]; shadows=[NSMenu new]; actions=[NSMenu new]; pointersMenu=[NSMenu new];
    [menu addItemWithTitle:@"体型" action:nil keyEquivalent:@""].submenu=sizes;
    [menu addItemWithTitle:@"描边" action:nil keyEquivalent:@""].submenu=outlines;
    [menu addItemWithTitle:@"阴影" action:nil keyEquivalent:@""].submenu=shadows;
    [menu addItemWithTitle:@"动作" action:nil keyEquivalent:@""].submenu=actions;
    [menu addItemWithTitle:@"指针" action:nil keyEquivalent:@""].submenu=pointersMenu;
    [menu addItemWithTitle:@"导入自定义角色…" action:@selector(importCompanionMenu:) keyEquivalent:@""];
    for (int i=0;i<3;i++) {
        NSMenuItem *m=[sizes addItemWithTitle:@[@"小 · 42 pt",@"中 · 58 pt",@"大 · 76 pt"][i] action:@selector(resize:) keyEquivalent:@""];
        m.tag=i; m.state=i==size;
    }
    for (int i=0;i<4;i++) {
        NSMenuItem *m=[outlines addItemWithTitle:@[@"无描边 (0%)",@"细描边 (25%)",@"标准描边 (50%)",@"超粗描边 (100%)"][i] action:@selector(chooseOutline:) keyEquivalent:@""];
        m.tag=i;
    }
    [self syncOutlineMenu];
    for (int i=0;i<4;i++) {
        NSMenuItem *m=[shadows addItemWithTitle:@[@"无阴影 (0%)",@"柔和阴影 (35%)",@"标准阴影 (65%)",@"浓郁阴影 (100%)"][i] action:@selector(chooseShadow:) keyEquivalent:@""];
        m.tag=i;
    }
    [self syncShadowMenu];
    NSArray *names=[pet.class actionNames];
    for (NSUInteger i=0;i<names.count;i++)
        [actions addItemWithTitle:names[i] action:@selector(act:) keyEquivalent:@""].tag=i+12;
    NSArray *pointerNames=@[@"系统箭头",@"小鱼干",@"肉球爪",@"胡萝卜",@"毛线球",@"小骨头",@"自定义指针"];
    for (int i=0;i<(int)pointerNames.count;i++) {
        NSMenuItem *pm=[pointersMenu addItemWithTitle:pointerNames[i]
                                               action:@selector(choosePointer:) keyEquivalent:@""];
        pm.tag=i;
    }
    [pointersMenu addItem:NSMenuItem.separatorItem];
    [pointersMenu addItemWithTitle:@"导入自定义指针…" action:@selector(importPointerMenu:) keyEquivalent:@""];
    pointersMenu.autoenablesItems=NO;
    [self syncPointerMenu];
    pauseItem=[menu addItemWithTitle:@"暂停陪伴" action:@selector(pause:) keyEquivalent:@""];
    launchItem=[menu addItemWithTitle:@"开机自启动" action:@selector(toggleLaunchAtLogin:) keyEquivalent:@""];
    [self syncLaunchMenu];
    [menu addItem:NSMenuItem.separatorItem];
    [menu addItemWithTitle:@"关于 TigerCursor" action:@selector(about:) keyEquivalent:@""];
    [menu addItemWithTitle:@"检查更新…" action:@selector(check:) keyEquivalent:@""];
    [menu addItemWithTitle:@"退出 TigerCursor" action:@selector(terminate:) keyEquivalent:@"q"];
    status.menu=menu;
    for (NSMenu *list in @[menu,sizes,outlines,shadows,actions,pointersMenu])
        for (NSMenuItem *m in list.itemArray) if (m.action && m.action!=@selector(terminate:)) m.target=self;
    for (NSString *name in @[NSWorkspaceWillSleepNotification,NSWorkspaceDidWakeNotification,
        NSWorkspaceScreensDidSleepNotification,NSWorkspaceScreensDidWakeNotification,
        NSWorkspaceSessionDidResignActiveNotification,NSWorkspaceSessionDidBecomeActiveNotification])
        [NSWorkspace.sharedWorkspace.notificationCenter addObserver:self selector:@selector(workspace:) name:name object:nil];
    NSEventMask wakeMask=NSEventMaskScrollWheel|NSEventMaskMouseMoved|
        NSEventMaskLeftMouseDown|NSEventMaskRightMouseDown|NSEventMaskOtherMouseDown|
        NSEventMaskLeftMouseDragged|NSEventMaskRightMouseDragged|NSEventMaskOtherMouseDragged;
    void (^handleEvent)(NSEvent *) = ^(NSEvent *event) {
        if (event.type==NSEventTypeLeftMouseDown) self->pendingButtons|=1;
        else if (event.type==NSEventTypeRightMouseDown) self->pendingButtons|=2;
        else if (event.type==NSEventTypeOtherMouseDown) self->pendingButtons|=4;
        else if (event.type==NSEventTypeScrollWheel) {
            if (event.momentumPhase!=NSEventPhaseNone) return;
            CGFloat delta=event.scrollingDeltaY ?: event.scrollingDeltaX;
            if (delta) self->wheel=delta>0 ? 1 : -1;
        }
        if (self->panel.visible) {
            if (self->pendingButtons || self->wheel) [self tick:nil];
            if (self->timer) [self rate:60];
        }
    };
    monitor=[NSEvent addGlobalMonitorForEventsMatchingMask:wakeMask handler:handleEvent];
    localMonitor=[NSEvent addLocalMonitorForEventsMatchingMask:wakeMask handler:^NSEvent *(NSEvent *event) {
        handleEvent(event);
        return event;
    }];
    if (selfTest) {
        pointerMode=0;
        [self refresh];
        BOOL ok=panel.visible && panel.ignoresMouseEvents && view.image.valid && actions.itemArray.count==14;
        [self pause:nil];
        ok=ok && !panel.visible && !timer && !displayLink;
        [self pause:nil];
        ok=ok && panel.visible && view.image.valid && (timer.valid || displayLink);
        [self showConsole:nil];
        ok=ok && console.visible && [console testPages];
        // Test custom companion + custom pointer import using an isolated synthetic PNG
        NSBitmapImageRep *sampleRep=[[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:64 pixelsHigh:64
            bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace
            bytesPerRow:64*4 bitsPerPixel:32];
        memset(sampleRep.bitmapData,0xaa,64*64*4);
        NSString *tmpPNG=[NSTemporaryDirectory() stringByAppendingPathComponent:
            [NSString stringWithFormat:@"tc-custom-%d.png",getpid()]];
        ok=ok && [[sampleRep representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:tmpPNG atomically:YES];
        NSURL *sampleURL=[NSURL fileURLWithPath:tmpPNG];
        NSDictionary *imported=[PCTiger importCustomCompanionFromURL:sampleURL];
        ok=ok && imported!=nil && PCTiger.customCompanions.count==1;
        if (imported) {
            NSString *cid=[@"custom:" stringByAppendingString:imported[@"id"]];
            [self selectCompanionID:cid];
            ok=ok && [pet.companionID isEqual:cid] && [PCTiger customThumbnail:imported[@"id"] pixels:120].valid;
            for (int g=12;g<=25;g++) ok=ok && [pet renderPose:g phase:M_PI_2 pixels:116].valid;
            [pet step:CACurrentMediaTime() point:NSMakePoint(320,300) bounds:NSMakeRect(0,0,800,600)
                reset:YES buttons:0 scroll:0 drag:NO size:1 reduced:NO];
            ok=ok && pet.picture.valid;
            ok=ok && [PCTiger removeCustomCompanion:imported[@"id"]] && PCTiger.customCompanions.count==0;
            [self selectCompanionID:NSStringFromClass(PCTiger.class)];
        }
        ok=ok && [PCTiger importCustomPointerFromURL:sampleURL] && PCTiger.customPointerImage.valid;
        [PCTiger removeCustomPointer];
        ok=ok && PCTiger.customPointerImage==nil;
        [NSFileManager.defaultManager removeItemAtPath:tmpPNG error:nil];
        [self pause:nil];
        [self enableAndClose];
        [self tick:nil];
        ok=ok && !console.visible && panel.visible;
        [self applicationShouldHandleReopen:NSApp hasVisibleWindows:YES];
        ok=ok && console.visible && (timer.valid || displayLink);
        double start=CACurrentMediaTime();
        [pet step:start point:NSMakePoint(300,300) bounds:NSMakeRect(0,0,800,600)
            reset:YES buttons:0 scroll:0 drag:NO size:1 reduced:NO];
        for (NSInteger i=0;i<14;i++) {
            double now=start+i*3;
            [pet performGesture:i+12 at:now];
            for (int k=0;k<30;k++) {
                [pet step:now+k/60. point:NSMakePoint(300,300) bounds:NSMakeRect(0,0,800,600)
                    reset:NO buttons:0 scroll:0 drag:NO size:i%3 reduced:NO];
                ok=ok && pet.picture.valid && NSContainsRect(NSMakeRect(0,0,800,600),pet.rect);
            }
        }
        for (Class c in PCTiger.companions) ok=checkFollow(c) && ok;
        for (NSImage *p in pointerArt) ok=ok && p.valid;
        // Test Launch at Login plist creation & cleanup (isolated temp path)
        self.launchAtLogin=YES;
        NSDictionary *agentPlist=[NSDictionary dictionaryWithContentsOfFile:[self launchAgentPath]];
        NSArray *agentArgs=agentPlist[@"ProgramArguments"];
        ok=ok && self.launchAtLogin && [agentPlist[@"Label"] isEqual:@"local.pawcursor.tiger"] &&
           [agentPlist[@"RunAtLoad"] boolValue] && [agentArgs containsObject:@"--autostart"];
        self.launchAtLogin=NO;
        ok=ok && !self.launchAtLogin && ![NSFileManager.defaultManager fileExistsAtPath:[self launchAgentPath]];
        [PCTiger cleanupTemporaryStorage];
        printf("7 groups, 10 built-in pets, 6 built-in pointers, custom pet+pointer import, launch-at-login, 14 gestures, 420 frames: %s\n",ok ? "OK" : "FAIL");
        exit(ok ? 0 : 1);
    }
    // Keep LaunchAgent path updated if user already enabled Launch at Login and moved/updated the app
    if (self.launchAtLogin) self.launchAtLogin=YES;
    [self refresh];
    BOOL autostart=[NSProcessInfo.processInfo.arguments containsObject:@"--autostart"];
    if (!autostart) [self showConsole:nil];
}
- (void)applicationWillTerminate:(NSNotification *)note {
    [displayLink invalidate]; [timer invalidate]; [updates stop]; fishArrow(nil);
    if (monitor) [NSEvent removeMonitor:monitor];
    if (localMonitor) [NSEvent removeMonitor:localMonitor];
}
@end

int main(void) {
    @autoreleasepool {
        NSApplication *app=NSApplication.sharedApplication;
        __attribute__((objc_precise_lifetime)) TigerApp *delegate=[TigerApp new];
        app.delegate=delegate;
        [app run];
        return 0;
    }
}
