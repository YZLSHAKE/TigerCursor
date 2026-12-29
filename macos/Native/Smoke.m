#import "App.h"
#import "TigerMesh.h"
#import "Tiger.h"
#import "Controls.h"

static void check(BOOL valid, NSString *message) {
    if (!valid) [NSException raise:@"PawSmokeCheck" format:@"%@",message];
}

// Render only our own view hierarchy, without screen recording or generating
// global input. No access to other windows or the user's desktop is needed.
BOOL PCSnapshot(NSView *view, NSString *filename) {
    NSString *out=NSProcessInfo.processInfo.environment[@"PAW_QA_DIR"];
    if (!out.length) return YES;
    [view layoutSubtreeIfNeeded];
    [view displayIfNeeded];
    NSBitmapImageRep *bitmap=[view bitmapImageRepForCachingDisplayInRect:view.bounds];
    if (!bitmap) return NO;
    [view cacheDisplayInRect:view.bounds toBitmapImageRep:bitmap];
    // An unrelated right-hand pane once cleared the live preview when
    // AppKit handed it a dirty rect larger than its bounds. Check the actual
    // composited pixels, not just whether a stage image was supplied.
    if (NSWidth(view.bounds)==936 && NSHeight(view.bounds)==578) {
        CGFloat ratio=bitmap.pixelsWide/NSWidth(view.bounds);
        NSColor *(^sample)(int,int)=^NSColor *(int x,int y) {
            return [[bitmap colorAtX:round(x*ratio) y:round(y*ratio)]
                colorUsingColorSpace:NSColorSpace.sRGBColorSpace];
        };
        BOOL colored=NO;
        for (int y=50;y<520;y+=50) {
            NSColor *p=sample(81,y);
            if (fmax(p.redComponent,p.blueComponent)-fmin(p.redComponent,p.blueComponent)>.055) colored=YES;
        }
        check(colored,@"studio preview is hidden");
        check(sample(21,21).alphaComponent>.99 && sample(21,556).alphaComponent>.99 &&
              sample(374,21).alphaComponent>.99 && sample(374,556).alphaComponent>.99,
              @"missing background behind the rounded preview");
    }
    NSData *data=[bitmap representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
    return data.length>1000 && [data writeToFile:[out stringByAppendingPathComponent:filename] atomically:YES];
}

static NSControl *control(NSView *root, SEL sel, NSInteger tag) {
    for (NSView *child in root.subviews) {
        if ([child isKindOfClass:NSControl.class]) {
            NSControl *item=(NSControl *)child;
            if (item.action==sel && item.tag==tag) return item;
        }
        NSControl *nested=control(child,sel,tag);
        if (nested) return nested;
    }
    return nil;
}
static PCChoice *button(NSView *root, SEL sel, NSInteger tag) {
    NSControl *result=control(root,sel,tag);
    return [result isKindOfClass:PCChoice.class] ? (PCChoice *)result : nil;
}
static void selectMenu(NSView *root,NSString *action,NSInteger tag,NSInteger item) {
    NSPopUpButton *menu=(NSPopUpButton *)control(root,NSSelectorFromString(action),tag);
    check(menu && [menu selectItemWithTag:item],@"popup entry");
    [menu sendAction:menu.action to:menu.target];
}

// Exercise bitmap conversion with a synthetic picture, without TCC access.
static void testSpace(void) {
    uint32_t *pixels=calloc(320*224,sizeof(*pixels));
    CGColorSpaceRef colors=CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx=CGBitmapContextCreate(NULL,640,448,8,640*4,colors,
        kCGBitmapByteOrder32Little | (CGBitmapInfo)kCGImageAlphaPremultipliedFirst);
    CGColorSpaceRelease(colors);
    check(ctx && pixels,@"sample test allocation");
    CGContextSetRGBFillColor(ctx,1,1,1,1);
    CGContextFillRect(ctx,CGRectMake(0,0,640,448));
    CGContextSetRGBFillColor(ctx,0,0,0,1);
    CGContextFillRect(ctx,CGRectMake(0,224,320,224));
    CGImageRef sample=CGBitmapContextCreateImage(ctx);
    check(!PCPaintSpace(NULL,320,224,pixels) && !PCPaintSpace(sample,640,448,pixels),
          @"reject invalid sample buffers");
    check(PCPaintSpace(sample,320,224,pixels) && !(pixels[11*320+21]&0xffffff) &&
          (pixels[11*320+280]&0xffffff)==0xffffff && (pixels[180*320+21]&0xffffff)==0xffffff,
          @"sample orientation and scale");
    CGImageRelease(sample);
    CGContextRelease(ctx);
    free(pixels);
}

#ifdef PAW_PACKS
static void testUpdates(PCApp *app, NSView *root) {
    check([app.item.menu indexOfItemWithTarget:app andAction:NSSelectorFromString(@"showUpdates:")]>=0 &&
          button(root,NSSelectorFromString(@"openUpdates:"),0) &&
          [app.studio.window.title hasSuffix:PCAppVersion()],@"TigerCursor release controls");
    check([PCUpdates.metadataURL.absoluteString isEqual:@"https://api.github.com/repos/YZLSHAKE/TigerCursor/releases/latest"] &&
          [PCUpdates.releasesURL.absoluteString isEqual:@"https://github.com/YZLSHAKE/TigerCursor/releases"],@"our release endpoints");
    NSMutableDictionary *r=[@{@"tag_name":@"v1.10.0",@"draft":@NO,@"prerelease":@NO} mutableCopy];
    check([[PCUpdates versionFromReply:r] isEqual:@"1.10.0"],@"release version");
    r[@"draft"]=@YES;
    check(![PCUpdates versionFromReply:r],@"skip draft");
    r[@"draft"]=@NO; r[@"prerelease"]=@YES;
    check(![PCUpdates versionFromReply:r],@"skip prerelease");
    r[@"prerelease"]=@NO; r[@"tag_name"]=@"v1.2.invalid";
    check(![PCUpdates versionFromReply:r] && ![PCUpdates versionFromReply:@[]],@"invalid release data");
}

// Re-group the bundled portraits in memory so a two-pack fixture can also
// exercise the overflow controls without creating any unsigned companions.
@interface PCPagingModel : PCModel
@property (nonatomic, copy) NSDictionary *largeGallery;
@end
@implementation PCPagingModel
- (NSDictionary *)data { return _largeGallery ?: super.data; }
@end
static void testPaging(void) {
    PCPagingModel *model=[[PCPagingModel alloc] initForTest:YES];
    NSMutableArray *first=[NSMutableArray array], *second=[NSMutableArray array];
    for (int i=0;i<47;i++) [(i<31 ? first : second) addObject:@(i)];
    NSMutableArray *groups=[NSMutableArray array];
    [groups addObject:@{@"key":@"test",@"en":@"Test",@"lines":@[
        @{@"en":@"First",@"ids":first},@{@"en":@"Second",@"ids":second}]}];
    for (int i=47;i<89;i++)
        [groups addObject:@{@"key":[NSString stringWithFormat:@"g%d",i],@"en":@(i).stringValue,
                            @"lines":@[@{@"ids":@[@(i)]}]}];
    NSMutableDictionary *data=[model.data mutableCopy];
    data[@"groups"]=groups;
    model.largeGallery=data;
    PCStudio *ui=[[PCStudio alloc] initWithModel:model];
    ui.window.alphaValue=0;
    [ui show];
    NSView *root=ui.window.contentView;
    SEL group=NSSelectorFromString(@"openGroup:"), pick=NSSelectorFromString(@"pick:");
    SEL species=NSSelectorFromString(@"turnSpecies:"), presets=NSSelectorFromString(@"turnPresets:");
    check(button(root,group,15).art.valid && !button(root,group,16),@"16 species per page");
    [button(root,species,-1) performClick:nil];
    check(button(root,group,42).art.valid && !button(root,group,0),@"wrap to the final species");
    [button(root,species,1) performClick:nil];
    [button(root,group,0) performClick:nil];
    PCChoice *last=button(root,pick,14);
    check(last.art.valid && NSMaxY(last.frame)<471 && !button(root,pick,15),@"15 presets above pager");
    [button(root,presets,1) performClick:nil];
    [button(root,presets,1) performClick:nil];
    check(ui.draft.index==30 && button(root,pick,30).art.valid,@"reach the third preset page");
    selectMenu(root,@"changeLine:",0,31);
    [button(root,presets,-1) performClick:nil];
    check(ui.draft.index==46 && button(root,pick,46).art.valid,@"wrap a second breed independently");
    selectMenu(root,@"changeLine:",0,0);
    check(ui.draft.index==30 && button(root,pick,30).art.valid && !model.live.index,
          @"remember the first breed's page without changing the applied partner");
    [ui close];
}
@interface PCPackCatalog (StockChecks)
+ (NSDictionary *)stockIndex:(NSArray *)views styles:(NSDictionary *)styles files:(NSMutableDictionary *)files;
@end
static void testStockIndex(NSDictionary *styles) {
    NSMutableArray *views=[NSMutableArray array];
    for (int id=0;id<89;id++) [views addObject:[NSString stringWithFormat:@"partner-0-%d.png",id]];
    for (int id=0;id<=40;id++) if (id!=2 && id!=3)
        [views addObject:[NSString stringWithFormat:@"partner-%d-%d.png",id<25 ? 1 : 2,id]];
    NSMutableDictionary *files=[NSMutableDictionary dictionary];
    NSDictionary<NSString *,PCPick *> *all=[PCPackCatalog stockIndex:views styles:styles files:files];
    check(all.count==127 && files.count==128 && all[@"stock.slot-88"].index==88 &&
        all[@"stock.slot-260"].kind==PCBubu && all[@"stock.slot-260"].index==2 &&
        all[@"stock.slot-281"].kind==PCBalls && !all[@"stock.slot-281"].index &&
        all[@"stock.slot-295"].index==14 && !all[@"stock.slot-296"] &&
        [files[@"partner-2-40"] isEqual:@"partner-2-40.png"],@"127 independent stock slots plus the group view");
    for (NSArray *invalid in @[@[@"../partner-0-0.png"],@[@"partner-0-00.png"],@[@"partner-0-89.png"],
        @[@"partner-1-2.png"],@[@"partner-1-3.png"],@[@"partner-1-25.png"],@[@"partner-2-24.png"],
        @[@"partner-2-40.png"],@[@"partner-2-29.png"],@[@"partner-3-0.png"],@[@0],
        @[@"partner-0-0.png",@"partner-0-0.png"]])
        check(![PCPackCatalog stockIndex:invalid styles:styles files:[NSMutableDictionary dictionary]],
            @"reject invalid, repeated or incomplete stock views");
}
static void waitForPacks(PCApp *app, BOOL (^ready)(void), NSString *message) {
    double end=CACurrentMediaTime()+10;
    while (!ready() && CACurrentMediaTime()<end) {
        @autoreleasepool {
            [app pollPackages];
            if (!ready()) [NSThread sleepForTimeInterval:.05];
        }
    }
    check(ready(),message);
}
#endif

@implementation PCApp (Smoke)
#ifdef PAW_PACKS
- (void)smokeStock:(NSString *)fixtures snap:(void (^)(NSString *))snap {
    PCStudio *ui=self.studio;
    PCModel *model=self.model;
    NSView *root=ui.window.contentView;
    NSFileManager *files=NSFileManager.defaultManager;
    NSString *source=[fixtures stringByAppendingPathComponent:@"stock"], *directory=self.companionDirectory;
    NSString *catFile=@"stock.slot-0.paw", *bubuFile=@"stock.slot-256.paw";
    NSString *installedCat=[directory stringByAppendingPathComponent:catFile];
    NSString *installedBubu=[directory stringByAppendingPathComponent:bubuFile];
    check(self.testing && model.testing && directory.isAbsolutePath && !model.catalog.stockCount &&
          ![files fileExistsAtPath:installedCat] && ![files fileExistsAtPath:installedBubu],@"private stock fixtures");
    testStockIndex(model.data[@"styles"]);
    PCPick *cat=[PCPick load:nil kind:PCCat], *bubu=[PCPick load:nil kind:PCBubu], *duo=[PCPick load:nil kind:PCDuo];
    NSImage *catArt=[model thumb:cat], *bubuArt=[model thumb:bubu], *duoArt=[model thumb:duo];
    NSString *catName=[model name:cat], *bubuName=[model name:bubu];
    NSArray *baseCat=[model appearance:cat], *baseBubu=[model appearance:bubu];
    NSDictionary *before=model.values, *extras=model.catalog.ids;
    PCModel *defaults=[[PCModel alloc] initForTest:YES catalog:model.catalog];
    [defaults select:bubu];
    NSMutableDictionary *legacy=[defaults.values mutableCopy];
    [legacy removeObjectForKey:@"lastDefault"];
    NSMutableArray *cap=[baseCat mutableCopy], *scarf=[baseBubu mutableCopy];
    cap[2]=@3; scarf[3]=@2;
    NSDictionary *looks=@{@"0":cap,@"256":scarf};
    PCModel *styled=[[PCModel alloc] initForTest:YES values:@{@"outfits":looks} catalog:model.catalog];

    check([self importPack:[source stringByAppendingPathComponent:catFile]],@"import stock black cat");
    waitForPacks(self,^BOOL{
        return model.catalog.stockCount==1 && ui.window.visible && ui.draft.kind==PCCat && !ui.draft.index;
    },@"preview a stock animal on its original slot");
    SEL pick=NSSelectorFromString(@"pick:");
    check(!ui.draft.packKey && !ui.catalogBusy && [ui.appearance[2] intValue]==2 &&
        [[model name:cat] isEqual:catName] && [model.catalog.ids isEqual:extras] && [model names:PCCat].count==91 &&
        [model.values isEqual:before] && button(root,pick,0).art.valid &&
        ![button(root,pick,0).art.TIFFRepresentation isEqual:catArt.TIFFRepresentation] &&
        [model thumb:bubu]==bubuArt,@"stock preview preserves names, extras, outfits and selection");
    [defaults useCatalog:model.catalog];
    [defaults select:defaults.previous];
    PCModel *migrated=[[PCModel alloc] initForTest:YES values:legacy catalog:model.catalog];
    [migrated select:migrated.previous];
    check([[defaults appearance:cat] isEqual:ui.appearance] && !defaults.outfits.count &&
          [[migrated appearance:cat] isEqual:ui.appearance] && !migrated.outfits.count,
          @"previous default follows updates for both old and new preferences");
    NSArray *matched=ui.appearance;
    PCModel *same=[[PCModel alloc] initForTest:YES values:@{@"outfits":@{@"0":matched}} catalog:model.catalog];
    [same select:bubu];
    same=[[PCModel alloc] initForTest:YES values:same.values catalog:model.catalog];
    [same select:same.previous];
    snap(@"13-stock-cat");

    check([self importPack:[source stringByAppendingPathComponent:bubuFile]],@"import stock Bubu");
    waitForPacks(self,^BOOL{
        return model.catalog.stockCount==2 && ui.draft.kind==PCBubu && !ui.draft.model;
    },@"preview Bubu in place while the gallery is open");
    [styled useCatalog:model.catalog];
    PCModel *copy=[[PCModel alloc] initForTest:YES values:styled.values catalog:model.catalog];
    check([ui.draft.styleKey isEqual:@"256"] && [ui.appearance[2] intValue]==2 && !ui.draft.packKey &&
        [[model name:bubu] isEqual:bubuName] && [model.catalog.ids isEqual:extras] && [model.values isEqual:before] &&
        [styled.outfits isEqual:looks] && [copy.outfits isEqual:looks] && [model thumb:duo]!=duoArt &&
        button(root,pick,0).art.valid && ![button(root,pick,0).art.TIFFRepresentation isEqual:bubuArt.TIFFRepresentation],
        @"revise Bubu and duo thumbnails without replacing custom looks");
    snap(@"14-stock-bubu");
    [button(root,NSSelectorFromString(@"editAppearance:"),0) performClick:nil];
    selectMenu(root,@"wear:",2,3);
    SEL history=NSSelectorFromString(@"history:");
    check(ui.catalogBusy && ![ui previewPack:@"stock.slot-0"],@"protect uncommitted Bubu edits");
    [button(root,history,0) performClick:nil];
    check(!ui.catalogBusy && [ui.appearance[2] intValue]==2,@"undo back to the current Bubu revision");
    check([files removeItemAtPath:installedCat error:NULL],@"remove stock cat revision");
    waitForPacks(self,^BOOL{
        return model.catalog.stockCount==1 && [model thumb:cat]==catArt && [ui.appearance[2] intValue]==2;
    },@"restore the cat independently while Bubu is on stage");
    check([[model appearance:cat] isEqual:baseCat] && ![model.catalog previewForKey:@"stock.slot-0"] &&
        [model.catalog previewForKey:@"stock.slot-256"].kind==PCBubu,@"only current revisions are previewable");
    check([files removeItemAtPath:installedBubu error:NULL],@"remove stock Bubu revision");
    waitForPacks(self,^BOOL{
        return !model.catalog.stockCount && ui.draft.kind==PCBubu && [ui.appearance isEqual:baseBubu];
    },@"restore stock default on stage without dismissing Studio");
    [copy useCatalog:model.catalog];
    [defaults useCatalog:model.catalog];
    [same useCatalog:model.catalog];
    [button(root,history,1) performClick:nil];
    check(ui.catalogBusy && [ui.appearance[2] intValue]==3,@"redo a custom outfit after a stock rollback");
    [button(root,history,0) performClick:nil];
    check(!ui.catalogBusy && [ui.appearance isEqual:baseBubu] && [[same appearance:cat] isEqual:matched],
          @"undo points to the latest default and explicit identical outfits remain custom");
    [button(root,NSSelectorFromString(@"showPresets:"),0) performClick:nil];
    check(button(root,pick,0).art==bubuArt && [model thumb:duo]==duoArt && [model thumb:cat]==catArt &&
        [copy.outfits isEqual:looks] && [[defaults appearance:cat] isEqual:baseCat] &&
        [model.catalog.ids isEqual:extras] && [model.values isEqual:before],@"restore original art and keep every override");
    snap(@"15-stock-restored");
    [self dismiss];
    fprintf(stdout,"AppKit stock OK: 127 slots, group art, preview, defaults, overrides and rollback.\n");
}
- (void)smokePacks:(NSString *)fixtures step:(void (^)(int))step snap:(void (^)(NSString *))snap {
    PCStudio *ui=self.studio;
    NSView *root=ui.window.contentView;
    PCModel *model=self.model;
    NSString *fox=@"paw.fennec-dune", *moon=@"paw.moon-fox";
    NSString *v1=[fixtures stringByAppendingPathComponent:@"packs/paw.fennec-dune.paw"];
    NSString *v2=[fixtures stringByAppendingPathComponent:@"packs-v2/paw.fennec-dune.paw"];
    NSString *other=[fixtures stringByAppendingPathComponent:@"packs/paw.moon-fox.paw"];
    // Smoke uses a private managed library. Only remove the exact files
    // installed below, never the signed fixtures themselves.
    NSFileManager *files=NSFileManager.defaultManager;
    NSString *directory=self.companionDirectory;
    NSString *installedFox=[directory stringByAppendingPathComponent:[fox stringByAppendingString:@".paw"]];
    NSString *installedMoon=[directory stringByAppendingPathComponent:[moon stringByAppendingString:@".paw"]];
    check(self.testing && model.testing && directory.isAbsolutePath &&
        ![files fileExistsAtPath:installedFox] && ![files fileExistsAtPath:installedMoon],
        @"isolated smoke catalog");
    testPaging();
    model.language=0;
    model.reduced=NO;
    model.findSpace=NO;
    NSDictionary *before=model.live.values;
    check([self importPack:v1],@"install signed fennec from menu");
    waitForPacks(self,^BOOL{
        return ui.window.visible && [ui.draft.packKey isEqual:fox];
    },@"open Studio to imported preview");
    check([model.live.values isEqual:before] && !model.outfits.count && !ui.catalogBusy &&
        [model names:PCCat].count==90 && ui.draft.index==89 &&
        [[model name:ui.draft] containsString:@"沙丘"] &&
        [model thumb:ui.draft].valid && [model toyImage:3].valid &&
        button(root,NSSelectorFromString(@"pick:"),89).art.valid,@"non-destructive first preview");
    NSData *portrait=[model thumb:ui.draft].TIFFRepresentation;
    snap(@"10-fennec-dune");
    NSUInteger voices=self.sound.decodedVoices;
    [self playAction:PCTestSound]; step(2);
    NSData *voice=self.sound.voiceData;
    check(self.sound.decodedVoices>voices && voice.length>44,@"fennec voice");
    [button(root,NSSelectorFromString(@"editAppearance:"),0) performClick:nil];
    selectMenu(root,@"wear:",2,2);
    NSArray *custom=[ui.appearance copy];
    check([custom[2] intValue]==2 && ui.catalogBusy && !model.outfits.count &&
          ![ui previewPack:fox] && ![self pollPackages],@"protect uncommitted pack edits");
    [self apply:ui.draft]; step(3);
    check([model.live.packKey isEqual:fox] && [[model appearance:model.live] isEqual:custom] &&
          [model.values[@"slot0"][@"pack"] isEqual:fox] && ![model.values[@"slot0"][@"index"] intValue] &&
          self.pet.canvas.picture.valid,@"apply fennec custom look using stable identity");
    PCModel *copy=[[PCModel alloc] initForTest:YES values:model.values catalog:model.catalog];
    check(copy.live.index==89 && [[copy appearance:copy.live] isEqual:custom],
          @"resolve saved external look on launch");

    [self open];
    check([self importPack:v2],@"import fennec revision");
    waitForPacks(self,^BOOL{
        return [ui.draft.packKey isEqual:fox] && [[model name:ui.draft] containsString:@"暮沙"];
    },@"refresh same-key preview");
    check([model.live.packKey isEqual:fox] && [[model style:ui.draft][@"look"][3] intValue]==1 &&
          [ui.appearance isEqual:custom] && [model thumb:ui.draft].valid &&
          ![portrait isEqual:[model thumb:ui.draft].TIFFRepresentation],@"updated art with prior override");
    snap(@"11-fennec-dusk-custom");
    voices=self.sound.decodedVoices;
    [self playAction:PCTestSound]; step(2);
    check(self.sound.decodedVoices>voices && self.sound.voiceData.length>44 &&
          ![voice isEqual:self.sound.voiceData],@"new revision plays a different voice");
    check([self importPack:other],@"install second companion");
    waitForPacks(self,^BOOL{ return [ui.draft.packKey isEqual:moon]; },@"preview moon fox");
    check(ui.draft.index==90 && [model.live.packKey isEqual:fox],@"preview preserves previous choice");
    [self apply:ui.draft]; step(2);
    check([files removeItemAtPath:installedFox error:NULL],@"remove first test pack");
    waitForPacks(self,^BOOL{
        return !model.catalog.ids[fox] && [model.live.packKey isEqual:moon] && model.live.index==89;
    },@"reindex remaining pack after removal");
    [copy useCatalog:model.catalog];
    check(!model.previous && !model.outfits.count &&
          [model.values[@"outfits"][@"@paw.fennec-dune"] isEqual:custom] &&
          !copy.live.index && [copy.live.packKey isEqual:fox] && [copy thumb:copy.live].valid,
          @"preserve removed identity without applying it to the next occupant");
    PCModel *offline=[[PCModel alloc] initForTest:YES values:model.values catalog:model.catalog];
    check([self importPack:v2],@"reinstall removed companion");
    waitForPacks(self,^BOOL{
        return [ui.draft.packKey isEqual:fox] && ui.window.visible && model.live.index==90;
    },@"reinstall reindexes current partner");
    [copy useCatalog:model.catalog];
    [offline useCatalog:model.catalog];
    check([model.live.packKey isEqual:moon] && [ui.appearance isEqual:custom] &&
          copy.live.index==89 && [[copy appearance:copy.live] isEqual:custom] &&
          [offline.previous.packKey isEqual:fox] && offline.previous.index==89 &&
          [[offline appearance:offline.previous] isEqual:custom],@"restore selection, history and clothes");
    snap(@"12-reinstalled");
    [self dismiss];
    [self smokeStock:fixtures snap:snap];
    check([files removeItemAtPath:installedFox error:NULL] &&
          [files removeItemAtPath:installedMoon error:NULL],@"clean up installed test packs");
    waitForPacks(self,^BOOL{ return [model names:PCCat].count==89; },@"restore built-in catalog");
    step(2);
    check(!model.live.index && [model.live.packKey isEqual:moon] && self.pet.canvas.picture.valid,
          @"render built-in fallback when the active pack disappears");
    fprintf(stdout,"AppKit packs OK: install, preview, apply, voice, revision, reorder, removal and reinstall.\n");
}
#endif
- (void)smoke {
    PCStudio *ui=self.studio;
    NSWindow *window=ui.window;
    PCModel *model=self.model;
    NSView *root=window.contentView;
    check(window.visible && !self.pet.visible,@"studio launch");
    check(self.frames>=6 && ui.stage.picture.valid,@"main run-loop animation timer");
    NSPoint target=[ui.stage convertPoint:NSMakePoint(144,166) toView:root.superview];
    check([root hitTest:target]==ui.stage,@"live preview mouse target");
    check(!ui.stage.mouseDownCanMoveWindow,@"dragging the kitten must not drag Studio");
    check(self.sound.loaded==16,@"decode 16 offline audio clips");
    check([model image:@"AppIcon"].valid && [model image:@"TrayTemplate"].valid &&
          self.item.button.image.template,@"app icon and menu template");
    PCModel *legacy=[[PCModel alloc] initForTest:YES values:@{
        @"active":@0,@"slot0":@{@"index":@13,@"place":@4,@"size":@2,@"screen":@421},
        @"gain0":@67,@"mute":@YES,@"reduced":@YES,@"language":@2}];
    check(legacy.outline && legacy.live.model==13 && legacy.live.display==421 &&
          legacy.live.size==2 && legacy.live.place==4 && legacy.reduced && legacy.muted &&
          legacy.levels[0].integerValue==67 && !legacy.outfits.count,@"2.2 preference migration");
    check(self.item.menu!=nil && self.item.button!=nil,@"status bar");
    [self menuNeedsUpdate:self.item.menu];
    check(self.item.menu.numberOfItems>=11,@"status menu items");
    check(PCButtons(1,NSEventModifierFlagOption)==4 &&
        PCButtons(1,NSEventModifierFlagControl)==2 && PCButtons(2,0)==2,@"trackpad mapping");
    NSPoint local=PCLocal(NSMakePoint(-750,1040),NSMakeRect(-1280,80,1280,1000));
    check(local.x==530 && local.y==40,@"screen origins");
    check([[PCPick load:@{@"index":@88,@"size":@4,@"place":@(PCClassicFollow+1)} kind:PCCat].values[@"place"] intValue]==0,
        @"invalid settings");
    check([PCPick load:@{@"index":@2} kind:PCBubu].model==4,@"reserved expression slots");
    testSpace();
    check(!model.findSpace && !model.reduced && model.distance==0,@"private by default");
    for (int kind=0;kind<4;kind++) for(int i=0;i<8;i++) {
        PCPick *p=[PCPick load:@{@"place":@(i)} kind:kind];
        check(p.place==i && p.spot==(i==PCClassicFollow ? -3 : i==PCPlayful ? -2 : i-1) && p.fixed==(p.spot>=0),
              @"all eight modes for all four partner groups");
    }
    for (int i=0;i<7;i++) check([model toyImage:i].valid,@"toy assets");
    for (int k=0;k<4;k++) {
        PCPick *p=[model.slots[k] copy];
        NSArray *names=[model names:k];
        for (NSInteger i=0;i<(NSInteger)names.count;i++) {
            p.index=i;
            check([model thumb:p].valid,@"gallery art");
        }
    }
    __block double time=CACurrentMediaTime();
    void (^step)(int)=^(int frames){
        for (int i=0;i<frames;i++) {
            @autoreleasepool { time+=1./60; [self drawAt:time]; }
        }
    };
    void (^snap)(NSString *)=^(NSString *name){
        step(2);
        check(ui.stage.picture.valid,@"stage image");
        check(PCSnapshot(root,[name stringByAppendingString:@".png"]),name);
    };
    window.appearance=[NSAppearance appearanceNamed:NSAppearanceNameAqua];
    step(15);
    check(PCSnapshot(ui.stage,@"00-stage.png"),@"standalone live stage");
    snap(@"01-species");
    check([model names:PCCat].count==89,@"pets gallery count");
    NSMutableIndexSet *reachable=[NSMutableIndexSet indexSet];
    NSInteger groupIndex=0;
    for (NSDictionary *group in model.data[@"groups"]) {
        NSButton *tile=button(root,NSSelectorFromString(@"openGroup:"),groupIndex++);
        check(tile && [(PCChoice *)tile art].valid,@"species tile");
        [tile performClick:nil];
        for (NSDictionary *line in group[@"lines"]) {
            if ([group[@"lines"] count]>1)
                selectMenu(root,@"changeLine:",0,[line[@"ids"][0] integerValue]);
            for (NSNumber *n in line[@"ids"]) {
                NSInteger idx=n.integerValue;
                check(idx>=0 && idx<89 && ![reachable containsIndex:idx],@"unique animal preset");
                [reachable addIndex:idx];
                PCChoice *choice=button(root,NSSelectorFromString(@"pick:"),idx);
                check(choice.art.valid && [model.words[@"petMoves"][idx] count]==13,@"reachable preset and actions");
            }
        }
        [button(root,NSSelectorFromString(@"showSpecies:"),0) performClick:nil];
    }
    check(reachable.count==89,@"all grouped presets reachable");
    [ui look:0]; snap(@"01-cats");
    for (NSInteger idx=12;idx<=13;idx++) {
        [ui look:idx==12 ? 14 : 0];
        PCChoice *pet=button(root,NSSelectorFromString(@"pick:"),idx);
        check(pet!=nil && pet.art.valid,@"new pet thumbnail");
        [pet performClick:nil]; step(30);
        check(ui.draft.index==idx && model.live.index==0,@"new pet preview");
        check([PCPick load:ui.draft.values kind:PCCat].index==idx,@"new pet settings");
        snap(idx==12 ? @"01-red-panda" : @"01-cameo");
    }
    [ui look:34];
    [button(root,NSSelectorFromString(@"editAppearance:"),0) performClick:nil];
    selectMenu(root,@"wear:",0,13);
    selectMenu(root,@"wear:",2,2);
    selectMenu(root,@"wear:",3,1);
    NSSegmentedControl *hair=(NSSegmentedControl *)control(root,NSSelectorFromString(@"hair:"),0);
    check(hair!=nil,@"hamster coat length");
    hair.selectedSegment=1;
    [hair sendAction:hair.action to:hair.target];
    NSColorWell *coatWell=(NSColorWell *)control(root,NSSelectorFromString(@"paint:"),0);
    check(coatWell!=nil,@"coat color well");
    coatWell.color=[NSColor colorWithSRGBRed:.2 green:.4 blue:.6 alpha:1];
    [coatWell sendAction:coatWell.action to:coatWell.target];
    NSArray *custom=[ui.appearance copy];
    check([custom[0] intValue]==13 && [custom[1] intValue]==1 && [custom[2] intValue]==2 &&
          [custom[3] intValue]==1 && [custom[4] unsignedIntValue]==0xff336699u,@"ARGB, markings, hair and accessories");
    snap(@"01-hamster-look");
    [button(root,NSSelectorFromString(@"resetLook:"),0) performClick:nil];
    check([ui.appearance isEqual:[model style:ui.draft][@"look"]],@"reset preset");
    [button(root,NSSelectorFromString(@"history:"),0) performClick:nil];
    check([ui.appearance isEqual:custom] && !model.outfits.count,@"undo stays a draft");
    [button(root,NSSelectorFromString(@"history:"),1) performClick:nil];
    check(!ui.draftOutfits.count,@"redo reset");
    [button(root,NSSelectorFromString(@"history:"),0) performClick:nil];
    PCModel *saved=[[PCModel alloc] initForTest:YES];
    [saved select:ui.draft outfits:ui.draftOutfits];
    PCModel *copy=[[PCModel alloc] initForTest:YES values:saved.values];
    check(copy.live.model==34 && [[copy appearance:copy.live] isEqual:custom],@"custom outfit survives relaunch");
    [ui look:82]; step(4);
    [button(root,NSSelectorFromString(@"showPresets:"),0) performClick:nil];
    snap(@"01-parrots");
    [ui page:1];
    check([button(root,NSSelectorFromString(@"play:"),4).title isEqual:model.words[@"petMoves"][82][3]],
        @"per-species action names");
    NSUInteger before=self.sound.decodedVoices;
    [button(root,NSSelectorFromString(@"play:"),PCTestSound) performClick:nil];
    step(2);
    check(self.sound.decodedVoices>before,@"species PCM preview decoded");
    before=self.sound.decodedVoices;
    model.muted=YES;
    [self playAction:PCTestSound]; step(2);
    check(self.sound.decodedVoices==before,@"mute suppresses preview");
    model.muted=NO;
    [ui page:0];
    [ui look:34];
    check([ui.appearance isEqual:custom],@"switching presets preserves drafts");
    [ui look:0]; step(2);
    NSEvent *optionClick=[NSEvent mouseEventWithType:NSEventTypeLeftMouseDown
        location:[ui.stage convertPoint:NSMakePoint(171,195) toView:nil]
        modifierFlags:NSEventModifierFlagOption timestamp:time windowNumber:window.windowNumber
        context:nil eventNumber:1 clickCount:1 pressure:1];
    [ui.stage mouseDown:optionClick]; step(15);
    PCChoice *coat=button(root,NSSelectorFromString(@"pick:"),3);
    check(coat!=nil,@"cat click target");
    [coat performClick:nil];
    check(ui.draft.index==3 && model.live.index==0,@"preview is not live");
    [ui page:1];
    PCChoice *meow=button(root,NSSelectorFromString(@"play:"),4);
    check(meow!=nil,@"action click target");
    [meow performClick:nil]; step(17);
    snap(@"02-actions");
    [ui page:0]; [ui family:PCBubu]; step(12);
    snap(@"03-bubu");
    [ui pin];
    check(ui.draft.place==5 && ui.draft.pinX>=0 && ui.draft.pinY<=1,@"free placement");
    [ui family:PCBalls]; [self playAction:5]; step(18);
    snap(@"04-balls");
    [ui family:PCDuo]; [self playAction:9]; step(22);
    check(PCSnapshot(ui.stage,@"00-duo.png"),@"standalone duo stage");
    snap(@"05-duo");
    [ui family:PCCat]; [ui page:2]; step(3);
    snap(@"06-toys");
    NSURL *user=[NSBundle.mainBundle URLForResource:@"toy-3" withExtension:@"png"];
    check([model importPNG:user] && model.custom.valid && model.toy==6,@"custom PNG");
    model.language=2; model.hotkeyAvailable=YES;
    window.appearance=[NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
    [ui page:3]; [ui refresh];
    NSSwitch *outline=(NSSwitch *)control(root,NSSelectorFromString(@"toggle:"),9);
    check(outline && model.outline,@"outline switch enabled by default");
    outline.state=NSControlStateValueOff;
    [outline sendAction:outline.action to:outline.target];
    check(!model.outline,@"outline change");
    snap(@"07-settings-en-dark");
    NSInteger savedMode=ui.draft.place;
    ui.draft.place=PCClassicFollow;
    [ui page:3];
    NSSwitch *guard=(NSSwitch *)control(root,NSSelectorFromString(@"toggle:"),10);
    NSSwitch *mark=(NSSwitch *)control(root,NSSelectorFromString(@"toggle:"),11);
    NSSwitch *clearance=(NSSwitch *)control(root,NSSelectorFromString(@"toggle:"),12);
    check(PCClassifyPointer(nil)==PCShapeUnavailable && PCClassifyPointer(NSCursor.arrowCursor)==0 &&
          PCClassifyPointer(NSCursor.pointingHandCursor)==0 && PCClassifyPointer(NSCursor.IBeamCursor)==PCTextCursor &&
          PCClassifyPointer(NSCursor.IBeamCursorForVerticalLayout)==PCTextCursor &&
          PCClassifyPointer(NSCursor.crosshairCursor)==PCPrecision &&
          PCClassifyPointer(NSCursor.resizeUpDownCursor)==PCPrecision,@"system pointer categories");
    check(model.pointerPolicy==4 && clearance && clearance.state==NSControlStateValueOn &&
          guard && mark && guard.state==NSControlStateValueOn && mark.state==NSControlStateValueOn,
          @"classic protection enabled by default");
    snap(@"07-classic-en-dark");
    guard.state=NSControlStateValueOff;
    [guard sendAction:guard.action to:guard.target];
    check(model.pointerPolicy==5,@"classic drag choice");
    clearance=(NSSwitch *)control(root,NSSelectorFromString(@"toggle:"),12);
    clearance.state=NSControlStateValueOff;
    [clearance sendAction:clearance.action to:clearance.target];
    check(!model.keepClear && model.pointerPolicy==5,@"classic head clearance");
    model.pointerPolicy=4;
    model.keepClear=YES;
    ui.draft.place=savedMode;
    [ui page:3];
#ifdef PAW_PACKS
    testUpdates(self,root);
#endif
    [ui page:0]; [ui family:PCBubu]; [ui look:14]; step(18);
    snap(@"07-bubu-en-dark");
    for (int lang=1;lang<5;lang++) {
        model.language=lang;
        [ui refresh];
        [ui family:lang%4];
        [ui page:0]; step(2);
        snap([NSString stringWithFormat:@"08-gallery-%d",lang]);
    }
    [self dismiss]; step(4);
    check(!window.visible && model.live.kind==0 && model.live.index==0 &&
          !model.outfits.count,@"dismiss cancels draft");
    check(self.pet.visible && !self.pet.opaque && self.pet.ignoresMouseEvents &&
        !self.pet.canBecomeKeyWindow && !self.pet.hasShadow,@"transparent desktop panel");
    check(self.pet.canvas.picture.valid && self.accessory.visible && self.accessory.ignoresMouseEvents,
        @"click-through toy and pet");
    check(PCSnapshot(self.pet.canvas,@"09-transparent.png"),@"transparent picture");
    [self togglePause]; step(1);
    check(model.paused && !self.pet.visible && !self.accessory.visible,@"pause");
    [self togglePause]; step(2);
    check(!model.paused && self.pet.visible,@"resume");
    [self open]; [ui family:PCBubu]; [ui look:2]; [ui pin];
    PCChoice *apply=button(root,NSSelectorFromString(@"apply:"),0);
    check(apply!=nil,@"apply click target");
    [apply performClick:nil]; step(3);
    check(model.live.kind==PCBubu && model.live.model==4 && model.live.place==5 &&
        model.previous.kind==PCCat && !window.visible && !self.accessory.visible,@"apply, pin and history");
    for (NSInteger k=2;k<=3;k++) {
        [self apply:model.slots[k]]; step(2);
        [self react:4 scroll:0]; step(6);
        check(self.pet.visible && self.pet.canvas.picture.valid,@"desktop gallery");
        check(self.rear.visible==(k==PCDuo) && self.rear.ignoresMouseEvents,@"duo layering");
        if (k==PCDuo) check(self.rear.canvas.picture.valid && self.rear.level<self.pet.level,@"cat behind Bubu");
    }
    [self apply:model.previous]; step(1);
    check(model.live.kind==PCBalls && model.previous.kind==PCDuo && !self.rear.visible,@"restore previous");
    model.levels[PCBalls]=@61;
    model.muted=YES; step(1);
    check([model gain:PCBalls]==0,@"mute");
    model.muted=NO;
    check([model gain:PCBalls]==61 && [model gain:PCCat]==35,@"independent gain");
    model.distance=2;model.findSpace=YES;model.reduced=YES;
    model.slots[PCCat].place=PCClassicFollow;model.pointerPolicy=12;model.keepClear=NO;model.slots[PCDuo].place=PCCustom;
    PCModel *restored=[[PCModel alloc] initForTest:YES values:model.values];
    check(!restored.outline && restored.findSpace && restored.reduced && restored.distance==2 &&
          restored.slots[PCCat].spot==-3 && restored.pointerPolicy==12 && !restored.keepClear && restored.slots[PCDuo].spot==4,@"companion preferences");
    check([restored.values isEqual:model.values] && restored.custom.valid &&
        restored.slots[PCBubu].place==5 && restored.previous.kind==PCDuo,@"preference round trip");
#ifdef PAW_PACKS
    NSString *fixtures=NSProcessInfo.processInfo.environment[@"PAWCURSOR_PACK_TEST_DIR"];
    if (fixtures.length) [self smokePacks:[NSURL fileURLWithPath:fixtures].path step:step snap:snap];
#endif
    [self menuNeedsUpdate:self.item.menu];
    NSInteger tiger=[self.item.menu indexOfItemWithTarget:self andAction:NSSelectorFromString(@"tigerMenu:")];
    check(tiger>=0,@"tiger menu");
    model.toy=0;
    [self.item.menu performActionForItemAtIndex:tiger];
    step(2);
    check(self.pet.visible && self.pet.ignoresMouseEvents && self.pet.canvas.picture.valid &&
          !self.rear.visible && !self.accessory.visible,@"tiger overlay");
    [self menuNeedsUpdate:self.item.menu];
    NSMenu *sizes=[self.item.menu itemWithTitle:@"橘福福大小"].submenu;
    check(sizes.numberOfItems==3,@"tiger size menu");
    [sizes performActionForItemAtIndex:0]; step(2);
    check(NSWidth(self.pet.frame)==42,@"small tiger");
    [sizes performActionForItemAtIndex:1]; step(2);
    check(NSWidth(self.pet.frame)==58,@"default tiger");
    NSImage *idle=self.pet.canvas.picture;
    PCTiger *walker=[PCTiger new];
    walker.flat=YES;
    BOOL atlas=[NSBundle.mainBundle URLForResource:@"Tiger" withExtension:@"png"]!=nil;
    check(walker.flat==atlas && walker.portrait.valid,@"load optional 2D atlas or remain in 3D");
    walker.flat=NO;
    PCCanvas *sample=[[PCCanvas alloc] initWithFrame:NSMakeRect(0,0,500,500)];
    sample.stage=YES;
    NSMutableSet *steps=[NSMutableSet set];
    for (int i=0;i<=140;i++) {
        BOOL resting=[walker step:1+i/60. point:NSMakePoint(200,200+.25*MIN(i,120)) bounds:sample.bounds
            reset:i==0 buttons:0 scroll:0 drag:NO size:0 reduced:NO canvas:sample];
        if (i<=40) check(NSMidY(sample.spriteRect)==200,@"fine movement stays planted");
        if (i>40 && i<=120) {
            check(!resting,@"slow walk active");
            if (!(i%10)) [steps addObject:sample.picture.TIFFRepresentation];
        }
        if (i==140) check(resting,@"slow walk settled");
    }
    check(steps.count>=6,@"slow walk poses");
    NSPoint still=NSMakePoint(200,230);
    [walker step:4.5 point:still bounds:sample.bounds reset:NO buttons:0 scroll:0 drag:NO size:0 reduced:NO canvas:sample];
    check(walker.tailSway,@"sway starts before random gestures");
    [walker step:8 point:still bounds:sample.bounds reset:NO buttons:0 scroll:0 drag:NO size:0 reduced:NO canvas:sample];
    check(walker.idleGesture,@"random idle starts");
    [walker step:8.1 point:still bounds:sample.bounds reset:NO buttons:1 scroll:0 drag:NO size:0 reduced:NO canvas:sample];
    check(!walker.idleGesture,@"click interrupts idle");
    [walker step:14 point:still bounds:sample.bounds reset:NO buttons:0 scroll:0 drag:NO size:0 reduced:YES canvas:sample];
    check(!walker.idleGesture && !walker.tailSway,@"reduced motion suppresses idle");
    [walker step:30 point:still bounds:sample.bounds reset:NO buttons:0 scroll:0 drag:NO size:0 reduced:NO canvas:sample];
    check(!walker.tailSway,@"sway stops during sleep");
    check(PCSnapshot(self.pet.canvas,@"10-tiger.png"),@"tiger snapshot");
    [self react:1 scroll:0]; step(1);
    check(self.pet.canvas.picture!=idle,@"tiger paw");
    step(40);
    check(self.pet.canvas.picture==idle,@"tiger idle");
    step(1140);
    check(self.pet.canvas.picture!=idle,@"tiger asleep");
    [self togglePause]; check(!self.pet.visible,@"tiger pause");
    [self togglePause]; step(2);
    check(self.pet.visible && self.pet.canvas.picture==idle,@"tiger resume");
    [self apply:model.slots[PCCat]]; step(2);
    model.language=0;
    window.appearance=[NSAppearance appearanceNamed:NSAppearanceNameAqua];
    [self open]; [ui family:PCCat]; [ui page:0]; step(2);
    PCChoice *tile=button(root,NSSelectorFromString(@"chooseTiger:"),0);
    check(tile.art.valid,@"tiger gallery card");
    [tile performClick:nil]; step(4);
    check(ui.tigerPreview && ui.stage.picture.valid,@"live tiger preview");
    snap(@"11-tiger-gallery");
    NSSegmentedControl *size=(id)control(root,NSSelectorFromString(@"sizeChanged:"),0);
    size.selectedSegment=2; [size sendAction:size.action to:size.target]; step(2);
    check(ui.tigerSize==2,@"tiger preview size");
    [ui page:1]; step(2);
    NSMutableSet *gestures=[NSMutableSet set];
    for(int action=12;action<=25;action++) {
        check(button(root,NSSelectorFromString(@"tigerAction:"),action)!=nil,@"action button");
        [gestures addObject:TigerRender(.45,.82,0,action,144).TIFFRepresentation];
    }
    check(gestures.count==14,@"distinct tiger actions");
    snap(@"13-tiger-actions");
    [ui page:2]; step(2);
    [button(root,NSSelectorFromString(@"chooseToy:"),2) performClick:nil]; step(2);
    check(model.toy==2,@"fish accessory");
    snap(@"12-tiger-pointer");
    [button(root,NSSelectorFromString(@"apply:"),0) performClick:nil]; step(3);
    check(self.tigerActive && self.tigerSize==2 && self.accessory.visible && NSWidth(self.pet.frame)==76,@"tiger and fish on desktop");
    [self menuNeedsUpdate:self.item.menu];
    NSInteger other=[self.item.menu indexOfItemWithTarget:self andAction:NSSelectorFromString(@"switchMenu:")];
    check(other>=0,@"other companion menu");
    [self.item.menu performActionForItemAtIndex:other]; step(3);
    check(!self.tigerActive && self.pet.canvas.picture.valid,@"switch directly from tiger");
    [self menuNeedsUpdate:self.item.menu];
    [self.item.menu performActionForItemAtIndex:[self.item.menu indexOfItemWithTarget:self andAction:NSSelectorFromString(@"tigerMenu:")]];
    step(3);
    [self open]; step(2);
    check(ui.tigerPreview && ui.tigerSize==2,@"tiger remembered");
    [ui family:PCCat]; [ui look:0]; step(2);
    [self apply:ui.draft]; step(3);
    check(!self.tigerActive,@"original from gallery");
    check(self.pet.canvas.picture!=idle && self.pet.canvas.picture.valid,@"original restored");
    NSBitmapImageRep *front=(NSBitmapImageRep *)TigerRender(0,0,0,0,144).representations.firstObject;
    NSBitmapImageRep *glance=(NSBitmapImageRep *)TigerRenderLook(0,.5,0,0,0,0,144).representations.firstObject;
    NSInteger row=front.bytesPerRow;
    check(memcmp(front.bitmapData,glance.bitmapData,row*70)!=0,@"head turns");
    check(memcmp(front.bitmapData+row*102,glance.bitmapData+row*102,row*42)==0,@"feet and paws stay still");
    for(int ear=0;ear<2;ear++) {
        NSBitmapImageRep *flick=(id)TigerRender(0,M_PI_2,0,24+ear,144).representations.firstObject;
        BOOL changed=NO;
        for(int y=0;y<144;y++) for(int x=0;x<144;x++) {
            NSInteger k=y*row+x*4;
            if (!memcmp(front.bitmapData+k,flick.bitmapData+k,4)) continue;
            check(y<45 && (ear ? x>80 : x<64),@"ear isolated from head and other ear");
            changed=YES;
        }
        check(changed,@"ear moves");
    }
    TigerTail tail={0};
    TigerTailStep(&tail,1./60,.6,CGPointZero,0);
    check(tail.active && tail.angle[2].x>tail.angle[0].x,@"tip trails root");
    BOOL rebound=NO;
    for(int i=0;i<120;i++) {
        TigerTailStep(&tail,1./60,0,CGPointZero,0);
        rebound|=tail.angle[2].x<0;
    }
    check(rebound && !tail.active,@"tail rebounds and sleeps");
    NSBitmapImageRep *rear=(id)TigerRender(M_PI,0,0,0,144).representations.firstObject;
    NSBitmapImageRep *wag=(id)TigerRender(M_PI,1,0,21,144).representations.firstObject;
    check(memcmp(rear.bitmapData+row*100,wag.bitmapData+row*100,row*44),@"wag moves tail");
    for(int sign=-1;sign<=1;sign+=2) {
        tail.sway=(simd_float2){sign*1.1f,0};
        NSBitmapImageRep *side=(id)TigerRenderLook(M_PI,M_PI,&tail,0,0,0,144).representations.firstObject;
        int left=0,right=0;
        for(int y=75;y<144;y++) for(int x=0;x<144;x++) {
            if(!side.bitmapData[y*row+4*x+3]) continue;
            if(x<42) left++;
            if(x>=102) right++;
        }
        check(sign*(left-right)>40,@"lifted tail sweeps across both sides");
    }
    NSMutableSet *angles=[NSMutableSet set];
    for (int i=0;i<72;i++) @autoreleasepool {
        NSImage *view=TigerRender(i*M_PI/36,0,0,0,128);
        check(view.valid,@"3D yaw render");
        [angles addObject:view.TIFFRepresentation];
    }
    check(angles.count==72,@"3D yaw must not snap to four directions");
    fprintf(stdout,"AppKit OK: %ld frames, %lu WAVs decoded, %lu play calls accepted, 5 languages, 4 roles, apply/back, pause and mouse passthrough.\n",
        (long)self.frames,(unsigned long)self.sound.loaded,(unsigned long)self.sound.triggered);
    fflush(stdout);
    [self finishTest:0];
}
@end
