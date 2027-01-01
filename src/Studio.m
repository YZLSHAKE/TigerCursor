#import "Studio.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

static NSColor *color(unsigned c) {
    return [NSColor colorWithSRGBRed:(c>>16)/255. green:((c>>8)&255)/255. blue:(c&255)/255. alpha:1];
}
static const unsigned ink=0x382f2a, muted=0x857971, orange=0xc84b1c, peach=0xffeee3;
static void box(NSRect r,CGFloat radius,unsigned c) {
    [color(c) setFill];
    [[NSBezierPath bezierPathWithRoundedRect:r xRadius:radius yRadius:radius] fill];
}
static void text(NSString *s, CGFloat x,CGFloat y,CGFloat size,CGFloat weight,unsigned c) {
    [s drawAtPoint:NSMakePoint(x,y) withAttributes:@{NSFontAttributeName:[NSFont systemFontOfSize:size weight:weight],
                                                      NSForegroundColorAttributeName:color(c)}];
}
static void centerText(NSString *s, CGFloat width,CGFloat y,CGFloat size,CGFloat weight,unsigned c) {
    NSDictionary *attrs=@{NSFontAttributeName:[NSFont systemFontOfSize:size weight:weight],
                          NSForegroundColorAttributeName:color(c)};
    CGFloat w=[s sizeWithAttributes:attrs].width;
    [s drawAtPoint:NSMakePoint(round((width-w)/2),y) withAttributes:attrs];
}
static void art(NSImage *image,NSRect rect) {
    [image drawInRect:rect fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1 respectFlipped:YES hints:nil];
}
static void symbol(NSString *name, CGFloat x,CGFloat y,CGFloat size,unsigned c) {
    NSImage *im=[[NSImage imageWithSystemSymbolName:name accessibilityDescription:nil]
        imageWithSymbolConfiguration:[NSImageSymbolConfiguration configurationWithHierarchicalColor:color(c)]];
    CGFloat scale=size/MAX(im.size.width,im.size.height);
    CGFloat w=im.size.width*scale,h=im.size.height*scale;
    art(im,NSMakeRect(x+(size-w)/2,y+(size-h)/2,w,h));
}

@interface Surface : NSView
@end
@implementation Surface
- (BOOL)isFlipped { return YES; }
- (void)drawRect:(NSRect)dirty {
    [(self==self.window.contentView ? NSColor.whiteColor : NSColor.clearColor) setFill];
    NSRectFillUsingOperation(dirty,NSCompositingOperationSourceOver);
}
@end

@interface Tile : NSButton
@property(copy) void (^paint)(NSRect);
@end
@implementation Tile
- (BOOL)isFlipped { return YES; }
- (void)drawRect:(NSRect)dirty {
    self.paint(self.bounds);
    if (self.highlighted) {
        [[NSColor colorWithWhite:0 alpha:.075] setFill];
        [[NSBezierPath bezierPathWithRoundedRect:self.bounds xRadius:12 yRadius:12] fill];
    }
}
@end

static Tile *button(NSView *parent,NSRect frame,NSString *title,id target,SEL action,NSInteger tag,void (^paint)(NSRect)) {
    Tile *b=[[Tile alloc] initWithFrame:frame];
    b.bordered=NO; b.title=title; b.target=target; b.action=action; b.tag=tag; b.paint=paint;
    [b setAccessibilityLabel:title];
    [parent addSubview:b];
    return b;
}
static void heading(NSView *parent,NSString *title,CGFloat y) {
    NSTextField *l=[NSTextField labelWithString:title];
    l.font=[NSFont boldSystemFontOfSize:18]; l.textColor=color(ink);
    l.frame=NSMakeRect(0,y,320,28); [parent addSubview:l];
}
static void scene(NSRect r) {
    NSBezierPath *clip=[NSBezierPath bezierPathWithRoundedRect:r xRadius:20 yRadius:20];
    [NSGraphicsContext saveGraphicsState];
    [clip addClip];
    [[[NSGradient alloc] initWithStartingColor:color(0xfff1d9) endingColor:color(0xffd4b6)] drawInRect:r angle:90];
    [color(0xffe9d3) setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(-110,195,478,194)] fill];
    [color(0xfff3e5) setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(64,214,418,164)] fill];

    symbol(@"sparkle",44,65,21,0xf3ad55); symbol(@"sparkle",251,35,26,0xffffff);
    symbol(@"sparkle",275,141,14,0xfff9ed); symbol(@"sparkle",28,165,12,0xffffff);
    [NSGraphicsContext restoreGraphicsState];
}

@implementation Studio {
    __weak id<StudioHost> host;
    NSMenu *actionMenu;
    NSArray<Class> *roster;
    NSArray<NSDictionary *> *customList;
    PCTiger *activePet;
    Class catCoat, bunnyCoat;
    NSArray<NSImage *> *pointerIcons;
    NSImage *customCursorIcon;
    NSView *root,*page;
    NSImageView *portrait;
    NSView *shadow;
    Tile *stage;
    PCTiger *previewPet;
    NSSlider *outlineSlider,*shadowSlider;
    NSTextField *outlineReadout,*shadowReadout;
    NSInteger tab,selectedSize,pointerMode;
    double outlineWidth,shadowStrength;
    BOOL stopped;
    CADisplayLink *animation;
    CFTimeInterval started;
    NSInteger gesture;
    NSMutableDictionary<NSString *,NSImage *> *thumbs;
}
- (instancetype)initWithHost:(id)owner actions:(NSMenu *)actions pointers:(NSArray<NSImage *> *)pointers {
    self=[super initWithContentRect:NSMakeRect(0,0,864,526)
        styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskMiniaturizable
        backing:NSBackingStoreBuffered defer:NO];
    if (!self) return nil;
    self.title=@"TigerCursor"; self.releasedWhenClosed=NO; self.delegate=self;
    self.collectionBehavior=NSWindowCollectionBehaviorMoveToActiveSpace;
    self.appearance=[NSAppearance appearanceNamed:NSAppearanceNameAqua];
    self.backgroundColor=NSColor.whiteColor;
    host=owner; actionMenu=actions; pointerIcons=pointers;
    thumbs=[NSMutableDictionary dictionary];
    NSMutableArray *groups=[PCTiger.companions mutableCopy];
    [groups removeObjectsInArray:PCTiger.catCoats];
    [groups removeObjectsInArray:PCTiger.bunnyCoats];
    [groups insertObject:PCTiger.catCoats.firstObject atIndex:2];
    [groups insertObject:PCTiger.bunnyCoats.firstObject atIndex:MIN((NSUInteger)5,groups.count)];
    roster=groups;
    NSString *savedCat=[NSUserDefaults.standardUserDefaults stringForKey:@"CatCoat"];
    catCoat=PCTiger.catCoats.firstObject;
    for (Class c in PCTiger.catCoats) if ([savedCat isEqual:NSStringFromClass(c)]) catCoat=c;
    NSString *savedBunny=[NSUserDefaults.standardUserDefaults stringForKey:@"BunnyCoat"];
    bunnyCoat=[savedBunny isEqual:NSStringFromClass(PCTiger.bunnyCoats.lastObject)] ? PCTiger.bunnyCoats.lastObject : PCTiger.bunnyCoats.firstObject;
    root=[[Surface alloc] initWithFrame:self.contentView.bounds]; self.contentView=root;
    NSView *sidebar=[[Surface alloc] initWithFrame:NSMakeRect(0,0,364,526)];
    sidebar.wantsLayer=YES; sidebar.layer.backgroundColor=color(0xfcfaf8).CGColor;
    [root addSubview:sidebar];
    __weak Studio *weak=self;
    stage=button(sidebar,NSMakeRect(20,14,324,228),@"移动鼠标预览，点击互动",self,@selector(wave:),0,^(NSRect r){ scene(r); });
    portrait=[[NSImageView alloc] initWithFrame:NSMakeRect(153,99,58,58)];
    portrait.imageScaling=NSImageScaleProportionallyUpOrDown;
    shadow=[NSView new]; shadow.hidden=YES;
    [sidebar addSubview:shadow];
    [sidebar addSubview:portrait];
    Tile *hover=button(sidebar,stage.frame,@"互动",self,@selector(wave:),0,^(NSRect r){});
    [hover addTrackingArea:[[NSTrackingArea alloc] initWithRect:stage.bounds
        options:NSTrackingMouseEnteredAndExited|NSTrackingMouseMoved|NSTrackingActiveAlways
        owner:self userInfo:nil]];
    self.acceptsMouseMovedEvents=YES;
    button(sidebar,NSMakeRect(22,248,320,60),@"伙伴状态",self,@selector(wave:),0,^(NSRect r){
        Studio *s=weak; if (!s || !s->activePet) return;
        text(s->activePet.companionName,0,2,20,NSFontWeightBold,ink);
        box(NSMakeRect(236,3,84,23),11,s->stopped ? 0xeeeae6 : 0xe5f3e9);
        text(s->stopped ? @"●  已暂停" : @"●  陪伴中",249,7,12,NSFontWeightMedium,s->stopped ? muted:0x30754e);
        text(s->activePet.companionTagline,0,33,13,NSFontWeightRegular,muted);
    });
    NSTextField *sizeLabel=[NSTextField labelWithString:@"伙伴大小"];
    sizeLabel.frame=NSMakeRect(23,322,80,22); sizeLabel.textColor=color(ink); sizeLabel.font=[NSFont boldSystemFontOfSize:14];
    [sidebar addSubview:sizeLabel];
    for (int i=0;i<3;i++) {
        NSString *name=@[@"小号",@"中号",@"大号"][i];
        button(sidebar,NSMakeRect(109+i*80,315,74,32),name,self,@selector(resizePet:),i,^(NSRect r){
            Studio *s=weak; BOOL on=s && s->selectedSize==i;
            box(r,10,on ? peach : 0xf1eeeb);
            centerText(name,r.size.width,7,13,NSFontWeightSemibold,on ? orange : ink);
        });
    }
    NSTextField *olLabel=[NSTextField labelWithString:@"角色描边"];
    olLabel.frame=NSMakeRect(23,364,74,22); olLabel.textColor=color(ink); olLabel.font=[NSFont boldSystemFontOfSize:14];
    [sidebar addSubview:olLabel];
    outlineSlider=[NSSlider sliderWithValue:0.35 minValue:0.0 maxValue:1.0 target:self action:@selector(slideOutline:)];
    outlineSlider.frame=NSMakeRect(102,361,190,26);
    outlineSlider.continuous=YES;
    outlineSlider.toolTip=@"滑动调节角色外轮廓描边粗细（最左关闭，最右超粗）";
    [sidebar addSubview:outlineSlider];
    outlineReadout=[NSTextField labelWithString:@"35%"];
    outlineReadout.frame=NSMakeRect(296,365,48,20);
    outlineReadout.alignment=NSTextAlignmentRight;
    outlineReadout.font=[NSFont monospacedDigitSystemFontOfSize:13 weight:NSFontWeightSemibold];
    outlineReadout.textColor=color(orange);
    [sidebar addSubview:outlineReadout];

    NSTextField *shLabel=[NSTextField labelWithString:@"角色阴影"];
    shLabel.frame=NSMakeRect(23,404,74,22); shLabel.textColor=color(ink); shLabel.font=[NSFont boldSystemFontOfSize:14];
    [sidebar addSubview:shLabel];
    shadowSlider=[NSSlider sliderWithValue:0.65 minValue:0.0 maxValue:1.0 target:self action:@selector(slideShadow:)];
    shadowSlider.frame=NSMakeRect(102,401,190,26);
    shadowSlider.continuous=YES;
    shadowSlider.toolTip=@"滑动调节角色脚底落地阴影深浅（最左关闭，最右最浓）";
    [sidebar addSubview:shadowSlider];
    shadowReadout=[NSTextField labelWithString:@"65%"];
    shadowReadout.frame=NSMakeRect(296,405,48,20);
    shadowReadout.alignment=NSTextAlignmentRight;
    shadowReadout.font=[NSFont monospacedDigitSystemFontOfSize:13 weight:NSFontWeightSemibold];
    shadowReadout.textColor=color(orange);
    [sidebar addSubview:shadowReadout];

    Tile *done=button(sidebar,NSMakeRect(20,456,324,50),@"启用并回到桌面",self,@selector(enable:),0,^(NSRect r){
        box(r,14,orange); symbol(@"desktopcomputer",86,15,20,0xffffff);
        text(@"启用并回到桌面",117,14,16,NSFontWeightSemibold,0xffffff);
    });
    done.keyEquivalent=@"\r";
    for (int i=0;i<4;i++) {
        NSString *title=@[@"伙伴",@"动作",@"指针",@"设置"][i];
        NSString *icon=@[@"pawprint.fill",@"sparkles",@"cursorarrow",@"gearshape"][i];
        button(root,NSMakeRect(388+115*i,20,107,42),title,self,@selector(changeTab:),i,^(NSRect r){
            Studio *s=weak; BOOL on=s && s->tab==i;
            if (on) box(r,12,peach);
            symbol(icon,24,12,18,on ? orange : muted);
            text(title,51,11,15,NSFontWeightSemibold,on ? orange : muted);
        });
    }
    NSBox *line=[NSBox new]; line.boxType=NSBoxSeparator; line.frame=NSMakeRect(388,78,452,1); [root addSubview:line];
    page=[[Surface alloc] initWithFrame:NSMakeRect(388,98,452,408)]; [root addSubview:page];
    [self center];
    return self;
}
- (void)changeTab:(NSButton *)item {
    tab=item.tag; [self reload];
}
- (void)resizePet:(NSButton *)sender { [host selectSize:sender.tag]; }
- (void)updateReadout:(NSTextField *)field value:(double)w {
    int pct=(int)llround(w*100.0);
    field.stringValue=pct<=0 ? @"无" : [NSString stringWithFormat:@"%d%%",pct];
    field.textColor=color(pct<=0 ? muted : orange);
}
- (void)slideOutline:(NSSlider *)sender {
    double val=sender.doubleValue;
    if (val<0.02) { val=0.0; sender.doubleValue=0.0; }
    BOOL dragging=NSApp.currentEvent.type==NSEventTypeLeftMouseDragged;
    outlineWidth=val;
    [self updateReadout:outlineReadout value:val];
    [host selectOutlineWidth:val liveOnly:dragging];
    if (dragging) {
        [thumbs removeAllObjects];
        portrait.image=[activePet renderPose:0 phase:0 pixels:320];
    }
}
- (void)slideShadow:(NSSlider *)sender {
    double val=sender.doubleValue;
    if (val<0.02) { val=0.0; sender.doubleValue=0.0; }
    BOOL dragging=NSApp.currentEvent.type==NSEventTypeLeftMouseDragged;
    shadowStrength=val;
    [self updateReadout:shadowReadout value:val];
    [host selectShadowStrength:val liveOnly:dragging];
    if (dragging) {
        [thumbs removeAllObjects];
        portrait.image=[activePet renderPose:0 phase:0 pixels:320];
    }
}
- (void)selectPet:(NSButton *)sender {
    NSInteger idx=sender.tag;
    if (idx<(NSInteger)roster.count) {
        Class choice=roster[idx];
        if (choice==PCTiger.catCoats.firstObject) choice=catCoat;
        else if (choice==PCTiger.bunnyCoats.firstObject) choice=bunnyCoat;
        NSString *cid=NSStringFromClass(choice);
        if (![cid isEqual:activePet.companionID]) [host selectCompanionID:cid];
        [self wave:nil];
        return;
    }
    NSInteger customIdx=idx-(NSInteger)roster.count;
    if (customIdx>=0 && customIdx<(NSInteger)customList.count) {
        NSString *cid=[@"custom:" stringByAppendingString:customList[customIdx][@"id"]];
        if (![cid isEqual:activePet.companionID]) [host selectCompanionID:cid];
        [self wave:nil];
    }
}
- (void)importCompanion:(id)sender { [self importCompanionSheet]; }
- (void)importCompanionSheet {
    NSOpenPanel *panel=NSOpenPanel.openPanel;
    panel.allowedContentTypes=@[UTTypeImage];
    panel.allowsMultipleSelection=NO;
    panel.canChooseDirectories=NO;
    panel.message=@"选择图片或动图（PNG / GIF / WebP / JPG）作为自定义桌面伙伴";
    [panel beginSheetModalForWindow:self completionHandler:^(NSModalResponse response) {
        if (response!=NSModalResponseOK || !panel.URL) return;
        NSDictionary *entry=[PCTiger importCustomCompanionFromURL:panel.URL];
        if (!entry) {
            NSAlert *alert=[NSAlert new];
            alert.messageText=@"无法导入角色图片";
            alert.informativeText=@"请选择有效的 PNG、GIF、WebP 或 JPG 图片（大小不超过 20 MB）。";
            [alert beginSheetModalForWindow:self completionHandler:nil];
            return;
        }
        [self->thumbs removeAllObjects];
        [self->host selectCompanionID:[@"custom:" stringByAppendingString:entry[@"id"]]];
        [self->host companionCatalogChanged];
    }];
}
- (void)deleteCurrentCustom:(id)sender {
    NSString *cid=activePet.customID;
    if (!cid.length) return;
    if ([PCTiger removeCustomCompanion:cid]) {
        [thumbs removeAllObjects];
        [host selectCompanionID:NSStringFromClass(PCTiger.class)];
        [host companionCatalogChanged];
    }
}
- (void)pointer:(NSButton *)sender {
    if (sender.tag==6 && !customCursorIcon) { [self importPointerSheet]; return; }
    if (pointerMode!=sender.tag) [host selectPointerMode:sender.tag];
}
- (void)importPointer:(id)sender { [self importPointerSheet]; }
- (void)importPointerSheet {
    NSOpenPanel *panel=NSOpenPanel.openPanel;
    panel.allowedContentTypes=@[UTTypeImage];
    panel.allowsMultipleSelection=NO;
    panel.canChooseDirectories=NO;
    panel.message=@"选择图片（推荐透明背景 PNG）作为自定义鼠标指针";
    [panel beginSheetModalForWindow:self completionHandler:^(NSModalResponse response) {
        if (response!=NSModalResponseOK || !panel.URL) return;
        if (![PCTiger importCustomPointerFromURL:panel.URL]) {
            NSAlert *alert=[NSAlert new];
            alert.messageText=@"无法导入指针图片";
            alert.informativeText=@"请选择有效的 PNG、WebP 或 JPG 图片（大小不超过 10 MB）。";
            [alert beginSheetModalForWindow:self completionHandler:nil];
            return;
        }
        [self->host reloadCustomPointer];
        [self->host selectPointerMode:6];
    }];
}
- (void)clearCustomPointer:(id)sender {
    [PCTiger removeCustomPointer];
    [host reloadCustomPointer];
    if (pointerMode==6) [host selectPointerMode:0];
}
- (void)wave:(id)sender { [self preview:16]; }
- (void)play:(NSButton *)sender { [self preview:sender.tag]; }
- (void)enable:(id)sender { [host enableAndClose]; }
- (void)place:(NSRect)rect {
    portrait.frame=rect;
    CGFloat w=rect.size.width;
    shadow.frame=NSMakeRect(NSMidX(rect)-w*.25,rect.origin.y+.84*w,.50*w,.06*w);
    shadow.layer.cornerRadius=w*.03;
}
- (NSImage *)cachedPoseForPet:(PCTiger *)pet pose:(NSInteger)pose phase:(double)phase pixels:(int)pixels {
    if (!pet) return nil;
    NSString *key=[NSString stringWithFormat:@"%@-%ld-%.3f-%d",pet.companionID,(long)pose,phase,pixels];
    NSImage *im=thumbs[key];
    if (!im) {
        im=[pet renderPose:pose phase:phase pixels:pixels];
        if (im) thumbs[key]=im;
    }
    return im;
}
- (NSImage *)cachedPose:(Class)cls pose:(NSInteger)pose phase:(double)phase pixels:(int)pixels {
    NSString *key=[NSString stringWithFormat:@"%@-%ld-%.3f-%d",NSStringFromClass(cls),(long)pose,phase,pixels];
    NSImage *im=thumbs[key];
    if (!im) {
        im=[cls pose:pose phase:phase pixels:pixels];
        if (im) thumbs[key]=im;
    }
    return im;
}
- (void)stopPreview {
    [animation invalidate]; animation=nil; gesture=0;
    NSInteger idx=MAX(0,MIN(2,selectedSize));
    // Exact 1:1 actual desktop screen sizes (小 42pt / 中 58pt / 大 76pt)
    CGFloat side=(CGFloat[]){42,58,76}[idx];
    [self place:NSMakeRect(182-side/2,128-side/2,side,side)];
    portrait.image=[self cachedPoseForPet:activePet pose:0 phase:0 pixels:220];
    previewPet=nil;
}
- (void)startPreview {
    animation=[self displayLinkWithTarget:self selector:@selector(frame:)];
    animation.preferredFrameRateRange=CAFrameRateRangeMake(30,60,60);
    [animation addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
}
- (void)preview:(NSInteger)pose {
    [animation invalidate]; animation=nil;
    previewPet=nil;
    NSInteger idx=MAX(0,MIN(2,selectedSize));
    CGFloat side=(CGFloat[]){42,58,76}[idx];
    [self place:NSMakeRect(182-side/2,128-side/2,side,side)];
    gesture=pose; started=CACurrentMediaTime();
    portrait.image=[activePet renderPose:pose phase:0 pixels:220];
    [self startPreview];
}
- (void)mouseEntered:(NSEvent *)event { [self mouseMoved:event]; }
- (void)mouseMoved:(NSEvent *)event {
    if (gesture || !self.visible || animation) return;
    NSPoint location=[stage convertPoint:event.locationInWindow fromView:nil];
    if (!NSPointInRect(location,stage.bounds)) return;
    [self startPreview];
}
- (void)mouseExited:(NSEvent *)event { if (!gesture) [self stopPreview]; }
- (BOOL)follow:(NSPoint)p time:(double)now {
    NSRect bounds=stage.bounds;
    BOOL reduced=NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion;
    if (!previewPet) {
        previewPet=[PCTiger companionWithID:activePet.companionID]; previewPet.stage=YES;
        [previewPet step:now-.02 point:NSMakePoint(162,134) bounds:bounds reset:YES buttons:0 scroll:0 drag:NO size:selectedSize reduced:reduced];
    }
    BOOL settled=[previewPet step:now point:p bounds:bounds reset:NO buttons:0 scroll:0 drag:NO size:selectedSize reduced:reduced];
    NSRect frame=previewPet.rect;
    frame.origin.x+=stage.frame.origin.x;
    frame.origin.y=NSMaxY(stage.frame)-NSMaxY(frame);
    [self place:frame];
    portrait.image=previewPet.picture;
    return settled;
}
- (void)frame:(CADisplayLink *)sender {
    if (!self.visible || self.miniaturized) { [self stopPreview]; return; }
    double now=sender.targetTimestamp;
    if (!gesture) {
        NSPoint p=[stage convertPoint:self.mouseLocationOutsideOfEventStream fromView:nil];
        if (!NSPointInRect(p,stage.bounds)) { [self stopPreview]; return; }
        if ([self follow:p time:now]) { [animation invalidate]; animation=nil; }
        return;
    }
    double t=(now-started)/[activePet.class duration:gesture];
    if (t>=1) { [self stopPreview]; return; }
    portrait.image=[activePet renderPose:gesture phase:NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion ? M_PI_2 : M_PI*t pixels:288];
}
- (void)windowWillClose:(NSNotification *)n { [self stopPreview]; }
- (void)syncSize:(NSInteger)size outlineWidth:(double)ow shadowStrength:(double)sh
          paused:(BOOL)paused pointerMode:(NSInteger)mode
   customPointer:(NSImage *)customPointer companion:(PCTiger *)companion {
    BOOL visChanged=fabs(outlineWidth-ow)>1e-4 || fabs(shadowStrength-sh)>1e-4;
    BOOL changed=visChanged || selectedSize!=size || ![activePet.companionID isEqual:companion.companionID];
    if ([PCTiger.catCoats containsObject:companion.class]) catCoat=companion.class;
    if ([PCTiger.bunnyCoats containsObject:companion.class]) bunnyCoat=companion.class;
    activePet=companion; selectedSize=size; outlineWidth=ow; shadowStrength=sh; stopped=paused;
    pointerMode=mode; customCursorIcon=customPointer;
    outlineSlider.doubleValue=ow;
    [self updateReadout:outlineReadout value:ow];
    shadowSlider.doubleValue=sh;
    [self updateReadout:shadowReadout value:sh];
    if (visChanged) [thumbs removeAllObjects];
    if (changed) [self stopPreview];
    [self reload];
}
- (void)actionCard:(NSInteger)tag rect:(NSRect)r {
    NSString *name=[actionMenu itemWithTag:tag].title;
    NSImage *im=[self cachedPoseForPet:activePet pose:tag phase:M_PI_2 pixels:140];
    button(page,r,name,self,@selector(play:),tag,^(NSRect b){
        box(b,13,0xf8f6f4);
        CGFloat w=MIN(b.size.width-4,b.size.height-25);
        art(im,NSMakeRect((b.size.width-w)/2,0,w,w));
        centerText(name,b.size.width,b.size.height-26,13,NSFontWeightMedium,ink);
    });
}
- (void)changeCoat:(NSSegmentedControl *)sender {
    NSInteger seg=sender.selectedSegment;
    if (seg>=0 && seg<(NSInteger)PCTiger.catCoats.count)
        [host selectCompanionID:NSStringFromClass(PCTiger.catCoats[seg])];
}
- (void)changeBunnyCoat:(NSSegmentedControl *)sender {
    NSInteger seg=sender.selectedSegment;
    if (seg>=0 && seg<(NSInteger)PCTiger.bunnyCoats.count)
        [host selectCompanionID:NSStringFromClass(PCTiger.bunnyCoats[seg])];
}
- (void)changeFollow:(NSSegmentedControl *)control {
    host.smartFollow=control.selectedSegment==0;
}
- (void)companions {
    heading(page,@"我的伙伴",0);
    if ([PCTiger.catCoats containsObject:activePet.class]) {
        NSTextField *label=[NSTextField labelWithString:@"花色"];
        label.textColor=color(muted); label.frame=NSMakeRect(166,4,36,23); [page addSubview:label];
        NSSegmentedControl *coat=[NSSegmentedControl segmentedControlWithLabels:@[@"芝麻",@"墨团",@"橘宝"]
            trackingMode:NSSegmentSwitchTrackingSelectOne target:self action:@selector(changeCoat:)];
        coat.frame=NSMakeRect(202,-1,250,29);
        coat.selectedSegment=[PCTiger.catCoats indexOfObject:activePet.class];
        [page addSubview:coat];
    } else if ([PCTiger.bunnyCoats containsObject:activePet.class]) {
        NSTextField *label=[NSTextField labelWithString:@"毛色"];
        label.textColor=color(muted); label.frame=NSMakeRect(207,4,36,23); [page addSubview:label];
        NSSegmentedControl *coat=[NSSegmentedControl segmentedControlWithLabels:@[@"雪白 · 团子",@"焦糖 · 奶糖"]
            trackingMode:NSSegmentSwitchTrackingSelectOne target:self action:@selector(changeBunnyCoat:)];
        coat.frame=NSMakeRect(241,-1,211,29);
        coat.selectedSegment=[PCTiger.bunnyCoats indexOfObject:activePet.class];
        [page addSubview:coat];
    } else if (activePet.customID.length) {
        button(page,NSMakeRect(344,-2,108,28),@"删除该角色",self,@selector(deleteCurrentCustom:),0,^(NSRect r){
            box(r,8,0xfeeceb);
            symbol(@"trash",11,7,14,0xc23b2b);
            text(@"删除角色",32,6,12,NSFontWeightMedium,0xc23b2b);
        });
    }
    customList=[PCTiger customCompanions];
    NSUInteger totalCards=roster.count+customList.count+1; // built-in + custom + import tile
    NSInteger cols=4;
    CGFloat cardW=106, cardH=82, stepX=115, stepY=88;
    NSView *grid=page;
    NSInteger activeRow=0;
    if (totalCards>8) {
        NSScrollView *list=[[NSScrollView alloc] initWithFrame:NSMakeRect(0,36,452,172)];
        list.hasVerticalScroller=YES; list.drawsBackground=NO;
        NSInteger rows=(NSInteger)((totalCards+cols-1)/cols);
        grid=[[Surface alloc] initWithFrame:NSMakeRect(0,0,452,rows*stepY)];
        list.documentView=grid; [page addSubview:list];
    }
    for (NSUInteger i=0;i<roster.count;i++) {
        BOOL cat=roster[i]==PCTiger.catCoats.firstObject;
        BOOL bunny=roster[i]==PCTiger.bunnyCoats.firstObject;
        Class c=cat ? catCoat : bunny ? bunnyCoat : roster[i];
        BOOL chosen=!activePet.customID && c==activePet.class;
        if (chosen) activeRow=(NSInteger)(i/cols);
        NSString *name=cat ? @"猫咪" : bunny ? @"垂耳兔" : [c displayName];
        NSImage *im=[self cachedPose:c pose:c==PCTiger.class ? 16 : 0 phase:M_PI_2 pixels:160];
        CGFloat x=(i%cols)*stepX, y=(grid==page ? 36 : 0)+(i/cols)*stepY;
        button(grid,NSMakeRect(x,y,cardW,cardH),name,self,@selector(selectPet:),i,^(NSRect r){
            box(r,12,chosen ? 0xf3864c : 0xf8f6f4);
            if (chosen) box(NSInsetRect(r,2,2),10,0xfff5ec);
            art(im,NSMakeRect(24,2,58,58));
            centerText(name,r.size.width,58,13,NSFontWeightSemibold,ink);
            if (chosen) symbol(@"checkmark.circle.fill",84,6,16,orange);
        });
    }
    for (NSUInteger j=0;j<customList.count;j++) {
        NSDictionary *entry=customList[j];
        NSString *cid=entry[@"id"], *name=entry[@"name"];
        BOOL chosen=[activePet.customID isEqual:cid];
        NSString *tkey=[@"cthumb-" stringByAppendingString:cid];
        NSImage *im=thumbs[tkey];
        if (!im) { im=[PCTiger customThumbnail:cid pixels:160]; if (im) thumbs[tkey]=im; }
        NSUInteger slot=roster.count+j;
        if (chosen) activeRow=(NSInteger)(slot/cols);
        CGFloat x=(slot%cols)*stepX, y=(grid==page ? 36 : 0)+(slot/cols)*stepY;
        button(grid,NSMakeRect(x,y,cardW,cardH),name,self,@selector(selectPet:),slot,^(NSRect r){
            box(r,12,chosen ? 0xf3864c : 0xf8f6f4);
            if (chosen) box(NSInsetRect(r,2,2),10,0xfff5ec);
            if (im) art(im,NSMakeRect(24,2,58,58));
            centerText(name,r.size.width,58,12,NSFontWeightSemibold,ink);
            if (chosen) symbol(@"checkmark.circle.fill",84,6,16,orange);
        });
    }
    NSUInteger addSlot=roster.count+customList.count;
    CGFloat addX=(addSlot%cols)*stepX, addY=(grid==page ? 36 : 0)+(addSlot/cols)*stepY;
    Tile *addBtn=button(grid,NSMakeRect(addX,addY,cardW,cardH),@"导入角色",self,@selector(importCompanion:),0,^(NSRect r){
        box(r,12,0xf8f6f4);
        symbol(@"plus.circle.fill",38,14,30,orange);
        centerText(@"导入角色",r.size.width,58,12,NSFontWeightSemibold,orange);
    });
    addBtn.toolTip=@"导入本地 PNG / GIF / WebP / JPG 作为自定义伙伴";
    if (grid!=page && activeRow>=2) [grid scrollPoint:NSMakePoint(0,(activeRow-1)*stepY)];
    heading(page,@"常用动作",217);
    button(page,NSMakeRect(352,213,100,32),@"全部动作",self,@selector(changeTab:),1,^(NSRect r){
        text(@"全部动作",25,7,13,NSFontWeightMedium,orange); symbol(@"chevron.right",82,10,12,orange);
    });
    for (int i=0;i<4;i++) [self actionCard:[activePet.class favorites][i].integerValue rect:NSMakeRect(i*116,251,104,114)];
    NSTextField *label=[NSTextField labelWithString:@"陪伴方式"];
    label.frame=NSMakeRect(0,383,78,22); label.font=[NSFont boldSystemFontOfSize:14]; [page addSubview:label];
    NSSegmentedControl *mode=[NSSegmentedControl segmentedControlWithLabels:@[@"智能陪伴",@"贴身跟随"]
        trackingMode:NSSegmentSwitchTrackingSelectOne target:self action:@selector(changeFollow:)];
    mode.frame=NSMakeRect(83,377,236,30);
    mode.selectedSegment=host.smartFollow?0:1;
    mode.toolTip=@"智能陪伴会先观察，鼠标移远一会儿再跟上。贴身跟随会立即追随。";
    [page addSubview:mode];
    NSTextField *hint=[NSTextField labelWithString:host.smartFollow?@"移远后再跟上":@"紧跟鼠标"];
    hint.frame=NSMakeRect(324,383,128,20); hint.alignment=NSTextAlignmentRight; hint.textColor=color(muted);
    [page addSubview:hint];
}
- (void)pointers {
    heading(page,@"选择指针",0);
    NSArray<NSString *> *titles=@[@"系统箭头",@"小鱼干",@"肉球爪",@"胡萝卜",@"毛线球",@"小骨头",
                                  customCursorIcon ? @"自定义指针" : @"导入指针"];
    for (int i=0;i<7;i++) {
        BOOL chosen=pointerMode==i;
        NSString *title=titles[i];
        NSImage *im=(i>=1 && i<=5 && i-1<(int)pointerIcons.count) ? pointerIcons[i-1] : (i==6 ? customCursorIcon : nil);
        CGFloat x=(i%4)*115, y=40+(i/4)*112;
        button(page,NSMakeRect(x,y,106,102),title,self,@selector(pointer:),i,^(NSRect r){
            box(r,14,chosen ? 0xf3864c : 0xf8f6f4);
            if (chosen) { box(NSInsetRect(r,2,2),12,0xfff5ec); symbol(@"checkmark.circle.fill",81,7,18,orange); }
            if (i==0) {
                symbol(@"cursorarrow",31,18,44,0x252328);
            } else if (im) {
                CGFloat f=46/MAX(1,MAX(im.size.width,im.size.height));
                CGFloat w=im.size.width*f, h=im.size.height*f;
                art(im,NSMakeRect(53-w/2,40-h/2,w,h));
            } else {
                symbol(@"photo.badge.plus",33,20,40,orange);
            }
            centerText(title,r.size.width,72,13,NSFontWeightSemibold,i==6 && !im ? orange : ink);
        });
    }
    button(page,NSMakeRect(0,274,customCursorIcon ? 290 : 452,42),@"导入自定义指针图片…",self,@selector(importPointer:),0,^(NSRect r){
        box(r,11,peach);
        symbol(@"photo.badge.plus",16,12,18,orange);
        text(self->customCursorIcon ? @"更换自定义指针图片…" : @"导入自定义指针图片…",44,12,14,NSFontWeightSemibold,orange);
    });
    if (customCursorIcon) {
        button(page,NSMakeRect(302,274,150,42),@"清除自定义指针",self,@selector(clearCustomPointer:),0,^(NSRect r){
            box(r,11,0xf8f6f4);
            symbol(@"trash",16,13,16,muted);
            text(@"清除指针",42,12,14,NSFontWeightMedium,muted);
        });
    }
    NSTextField *hint=[NSTextField wrappingLabelWithString:@"内置 5 款趣味指针及自定义指针（支持透明 PNG / WebP / JPG），点击热点均位于左上角尖端。暂停陪伴或正常退出时自动恢复系统箭头。"];
    hint.frame=NSMakeRect(2,330,448,68); hint.textColor=color(muted); [page addSubview:hint];
}
- (void)repository:(id)sender {
    [NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:@"https://github.com/YZLSHAKE/TigerCursor"]];
}
- (NSImageView *)supportImage:(NSInteger)index {
    NSString *file=index ? @"WeChat" : @"Alipay";
    NSImageView *v=[[NSImageView alloc] initWithFrame:NSMakeRect(0,0,320,320)];
    v.imageScaling=NSImageScaleProportionallyUpOrDown;
    NSURL *url=[NSBundle.mainBundle URLForResource:file withExtension:@"jpg"];
    if (url) v.image=[[NSImage alloc] initByReferencingURL:url];
    return v;
}
- (void)support:(NSButton *)sender {
    NSAlert *alert=[NSAlert new];
    alert.messageText=sender.tag ? @"微信赞赏" : @"支付宝赞赏";
    alert.informativeText=@"感谢支持！赞赏完全自愿，所有功能免费使用。";
    alert.accessoryView=[self supportImage:sender.tag];
    [alert addButtonWithTitle:@"关闭"];
    [alert beginSheetModalForWindow:self completionHandler:nil];
}
- (void)toggleLaunchAtLogin:(NSSwitch *)sender {
    host.launchAtLogin=(sender.state==NSControlStateValueOn);
    sender.state=host.launchAtLogin ? NSControlStateValueOn : NSControlStateValueOff;
    [self reload];
}
- (void)settings {
    heading(page,@"桌面与应用",0);
    BOOL autoOn=host.launchAtLogin;
    button(page,NSMakeRect(0,32,452,44),@"开机自启动",self,@selector(toggleLaunchRow:),0,^(NSRect r){
        box(r,11,autoOn ? 0xfff5ec : 0xf8f6f4);
        symbol(@"sunrise.fill",14,12,20,autoOn ? orange : muted);
        text(@"开机自启动",44,7,14,NSFontWeightSemibold,ink);
        text(@"登录 macOS 后在菜单栏静默启动陪伴",44,24,11,NSFontWeightRegular,muted);
    });
    NSSwitch *autoSwitch=[NSSwitch new];
    autoSwitch.frame=NSMakeRect(398,42,42,24);
    autoSwitch.state=autoOn ? NSControlStateValueOn : NSControlStateValueOff;
    autoSwitch.target=self;
    autoSwitch.action=@selector(toggleLaunchAtLogin:);
    autoSwitch.toolTip=@"开启后，每次登录 macOS 自动在菜单栏静默启动 TigerCursor";
    [page addSubview:autoSwitch];

    NSArray *titles=@[stopped ? @"恢复陪伴" : @"暂停陪伴",@"检查更新…",@"关于 TigerCursor",@"退出 TigerCursor"];
    NSArray *icons=@[stopped ? @"play.fill" : @"pause.fill",@"arrow.triangle.2.circlepath",@"info.circle",@"power"];
    for (int i=0;i<4;i++) {
        SEL action=(SEL[]){@selector(pause:),@selector(check:),@selector(about:),@selector(terminate:)}[i];
        button(page,NSMakeRect((i%2)*232,84+i/2*50,220,42),titles[i],i==3 ? NSApp : host,action,0,^(NSRect r){
            box(r,11,0xf8f6f4); symbol(icons[i],14,12,18,orange);
            text(titles[i],44,12,14,NSFontWeightMedium,ink);
        });
    }
    heading(page,@"项目与支持",186);
    button(page,NSMakeRect(0,218,452,40),@"GitHub 源仓库",self,@selector(repository:),0,^(NSRect r){
        box(r,11,0xf8f6f4); symbol(@"chevron.left.forwardslash.chevron.right",15,10,19,ink);
        text(@"GitHub 源仓库",45,11,14,NSFontWeightSemibold,ink);
        text(@"YZLSHAKE/TigerCursor",248,12,13,NSFontWeightRegular,muted);
        symbol(@"arrow.up.right",418,13,14,muted);
    });
    Tile *star=button(page,NSMakeRect(0,266,452,40),@"如果你喜欢我们的软件，请点 Star",self,@selector(repository:),0,^(NSRect r){
        box(r,11,peach); symbol(@"star.fill",15,10,19,0xed941c);
        text(@"如果你喜欢我们的软件，请点 Star",45,11,14,NSFontWeightSemibold,orange);
        symbol(@"arrow.up.right",418,13,14,orange);
    });
    star.toolTip=@"打开 GitHub 仓库后，点击右上角的 Star";
    for (int i=0;i<2;i++) {
        NSString *name=i ? @"微信赞赏" : @"支付宝赞赏";
        button(page,NSMakeRect(i*232,314,220,42),name,self,@selector(support:),i,^(NSRect r){
            box(r,11,i ? 0xeaf8f0 : 0xeef5ff); unsigned c=i ? 0x167249 : 0x1968c8;
            symbol(@"qrcode",16,11,19,c); text(name,45,11,14,NSFontWeightSemibold,c);
        });
    }
    NSTextField *version=[NSTextField labelWithString:[NSString stringWithFormat:@"TigerCursor %@  ·  Build %@     免费使用，赞赏自愿。",
        NSBundle.mainBundle.infoDictionary[@"CFBundleShortVersionString"],NSBundle.mainBundle.infoDictionary[@"CFBundleVersion"]]];
    version.frame=NSMakeRect(0,372,452,22); version.textColor=color(muted); [page addSubview:version];
}
- (void)toggleLaunchRow:(id)sender {
    host.launchAtLogin=!host.launchAtLogin;
    [self reload];
}
- (void)reload {
    for (NSView *v in [page.subviews copy]) [v removeFromSuperview];
    for (NSView *v in root.subviews) v.needsDisplay=YES;
    for (NSView *v in root.subviews.firstObject.subviews) v.needsDisplay=YES;
    switch (tab) {
        case 0: [self companions]; break;
        case 1:
            heading(page,@"动作预览",0);
            for (int i=0;i<actionMenu.numberOfItems;i++)
                [self actionCard:[actionMenu itemAtIndex:i].tag rect:NSMakeRect((i%5)*92,40+i/5*124,84,113)];
            break;
        case 2: [self pointers]; break;
        case 3: [self settings]; break;
    }
}
- (BOOL)capturePage:(NSInteger)index {
    NSString *dir=NSProcessInfo.processInfo.environment[@"TIGER_QA"];
    if (!dir) return YES;
    NSBitmapImageRep *rep=[root bitmapImageRepForCachingDisplayInRect:root.bounds];
    [root cacheDisplayInRect:root.bounds toBitmapImageRep:rep];
    NSString *path=[dir stringByAppendingPathComponent:[NSString stringWithFormat:@"%ld.png",(long)index]];
    return [[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:path atomically:YES];
}
- (BOOL)testPages {
    BOOL ok=portrait.image.valid;
    for (int i=0;i<4;i++) {
        tab=i; [self reload]; [self displayIfNeeded];
        ok=ok && page.subviews.count>1;
        ok=[self capturePage:i] && ok;
    }
    for (NSView *v in root.subviews) {
        if ([v isKindOfClass:Tile.class] && v.tag==1) [(Tile *)v performClick:nil];
    }
    ok=ok && tab==1;
    for (NSView *v in page.subviews) {
        if (![v isKindOfClass:Tile.class]) continue;
        [(Tile *)v performClick:nil];
        ok=ok && animation!=nil && gesture==v.tag;
    }
    for (int i=0;i<2;i++) ok=ok && [self supportImage:i].image.valid;
    tab=0; [self reload];
    NSString *initialID=activePet.companionID;
    NSInteger originalSize=selectedSize;
    for (Class c in PCTiger.companions) {
        [host selectCompanionID:NSStringFromClass(c)];
        [self stopPreview];
        ok=ok && [self capturePage:4+[PCTiger.companions indexOfObject:c]];
        ok=ok && [[actionMenu itemWithTag:23].title isEqual:[c actionNames][11]];
        CGFloat width=0;
        for (int i=0;i<3;i++) {
            [host selectSize:i];
            ok=ok && activePet.class==c && portrait.frame.size.width>width;
            width=portrait.frame.size.width;
            double t=CACurrentMediaTime();
            [self follow:NSMakePoint(30,70) time:t];
            CGFloat left=NSMidX(portrait.frame);
            for (int k=1;k<=8;k++) [self follow:NSMakePoint(294,210) time:t+k*.03];
            ok=ok && portrait.image.valid && NSMidX(portrait.frame)>left && NSContainsRect(stage.frame,portrait.frame);
            [self stopPreview];
        }
        for (int i=12;i<=25;i++) ok=ok && [c pose:i phase:M_PI_2 pixels:144].valid;
    }
    ok=ok && roster.count==7 && activePet.class==PCTiger.bunnyCoats.lastObject;
    [host selectCompanionID:NSStringFromClass(PCTiger.catCoats.lastObject)];
    for (NSView *v in page.subviews) {
        if (![v isKindOfClass:NSSegmentedControl.class] || [(NSControl *)v action]!=@selector(changeCoat:)) continue;
        NSSegmentedControl *selector=(NSSegmentedControl *)v;
        selector.selectedSegment=0;
        [self changeCoat:selector];
        break;
    }
    ok=ok && activePet.class==PCTiger.catCoats.firstObject;
    // Verify continuous outline widths & shadow strengths render cleanly and restore defaults
    double origOutline=outlineWidth, origShadow=shadowStrength;
    double samples[]={0.0, 0.35, 0.70, 1.0};
    for (int i=0;i<4;i++) {
        [host selectOutlineWidth:samples[i] liveOnly:NO];
        [host selectShadowStrength:samples[i] liveOnly:NO];
        ok=ok && fabs(outlineWidth-samples[i])<1e-3 && fabs(shadowStrength-samples[i])<1e-3 && portrait.image.valid;
    }
    [host selectOutlineWidth:origOutline liveOnly:NO];
    [host selectShadowStrength:origShadow liveOnly:NO];
    [host selectCompanionID:initialID]; [host selectSize:originalSize];
    [self preview:16];
    return ok && animation!=nil;
}
@end
