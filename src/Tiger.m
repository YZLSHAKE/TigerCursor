#import "Tiger.h"
#import "TigerMesh.h"
#import <ImageIO/ImageIO.h>

@interface Chinatsu : PCTiger @end
@interface TuxedoCat : PCTiger @end
@interface MidnightCat : TuxedoCat @end
@interface GingerCat : TuxedoCat @end
@interface Shiba : PCTiger @end
@interface RedFox : PCTiger @end
@interface Bunny : PCTiger @end
@interface CaramelBunny : Bunny @end
@interface RedPanda : PCTiger @end
@interface PCCustomPet : PCTiger
- (instancetype)initWithEntry:(NSDictionary *)entry directory:(NSString *)dir;
@end

static NSString *customStorageRoot;
static NSString *storageDir(void) {
    if (customStorageRoot) return customStorageRoot;
    NSString *base=NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory,NSUserDomainMask,YES).firstObject;
    return [base stringByAppendingPathComponent:@"TigerCursor"];
}
static NSString *companionsDir(void) {
    return [storageDir() stringByAppendingPathComponent:@"Companions"];
}
static NSString *companionsIndexPath(void) {
    return [companionsDir() stringByAppendingPathComponent:@"index.json"];
}
static NSString *customPointerPath(void) {
    return [storageDir() stringByAppendingPathComponent:@"custom-pointer.png"];
}
static CGImageRef decodeThumbnail(CGImageSourceRef src, size_t index, int maxPixel) {
    NSDictionary *opts=@{
        (__bridge NSString *)kCGImageSourceCreateThumbnailFromImageAlways:@YES,
        (__bridge NSString *)kCGImageSourceShouldCacheImmediately:@YES,
        (__bridge NSString *)kCGImageSourceCreateThumbnailWithTransform:@YES,
        (__bridge NSString *)kCGImageSourceThumbnailMaxPixelSize:@(maxPixel)
    };
    return CGImageSourceCreateThumbnailAtIndex(src,index,(__bridge CFDictionaryRef)opts);
}
static double frameDelay(CGImageSourceRef src, size_t index) {
    NSDictionary *props=(__bridge_transfer NSDictionary *)CGImageSourceCopyPropertiesAtIndex(src,index,NULL);
    NSDictionary *gif=props[(__bridge NSString *)kCGImagePropertyGIFDictionary];
    NSNumber *d=gif[(__bridge NSString *)kCGImagePropertyGIFUnclampedDelayTime] ?: gif[(__bridge NSString *)kCGImagePropertyGIFDelayTime];
    if (!d) {
        NSDictionary *png=props[(__bridge NSString *)kCGImagePropertyPNGDictionary];
        d=png[(__bridge NSString *)kCGImagePropertyAPNGUnclampedDelayTime] ?: png[(__bridge NSString *)kCGImagePropertyAPNGDelayTime];
    }
    double val=d.doubleValue;
    return val>=.02 ? val : .1;
}
static NSImage *drawCustomSprite(NSImage *src, int pixels, BOOL flipX, double tx, double ty,
                                 double angle, double sx, double sy, double alpha) {
    if (!src || !src.valid || pixels<=0) return nil;
    NSBitmapImageRep *rep=[[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:pixels pixelsHigh:pixels
        bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace
        bytesPerRow:pixels*4 bitsPerPixel:32];
    if (!rep) return nil;
    rep.size=NSMakeSize(pixels,pixels);
    [NSGraphicsContext saveGraphicsState];
    NSGraphicsContext.currentContext=[NSGraphicsContext graphicsContextWithBitmapImageRep:rep];
    NSGraphicsContext.currentContext.imageInterpolation=NSImageInterpolationHigh;
    // Adjustable soft grounded contact shadow under custom imported sprites too
    double shStr=TigerShadowStrength();
    if (shStr>0.005) {
        double lift=fmax(0.0,ty);
        double shScale=1.0/(1.0+lift*2.2);
        CGFloat srx=pixels*(0.19+0.26*shStr)*shScale, sry=pixels*(0.06+0.12*shStr)*shScale;
        NSRect shRect=NSMakeRect(pixels*(0.5+tx)-srx,pixels*0.16-sry,srx*2,sry*2);
        NSGradient *shGrad=[[NSGradient alloc] initWithStartingColor:[NSColor colorWithSRGBRed:.09 green:.06 blue:.05 alpha:fmin(0.88,(0.24+0.64*shStr)*shScale)*alpha]
                                                         endingColor:[NSColor colorWithSRGBRed:.09 green:.06 blue:.05 alpha:0]];
        [shGrad drawInBezierPath:[NSBezierPath bezierPathWithOvalInRect:shRect] relativeCenterPosition:NSZeroPoint];
    }
    NSAffineTransform *xf=[NSAffineTransform transform];
    [xf translateXBy:pixels*(.5+tx) yBy:pixels*(.5+ty)];
    if (angle) [xf rotateByRadians:angle];
    [xf scaleXBy:(flipX ? -sx : sx) yBy:sy];
    [xf concat];
    NSSize s=src.size;
    CGFloat maxDim=MAX(1,MAX(s.width,s.height));
    double ow=TigerOutlineWidth();
    CGFloat fit=(pixels*(0.78-0.08*ow))/maxDim;
    CGFloat w=s.width*fit, h=s.height*fit;
    if (ow>0.005) {
        CGFloat rad=(1.2+11.5*ow)*(pixels/220.0);
        NSImage *tint=[[NSImage alloc] initWithSize:NSMakeSize(MAX(1,ceil(w)),MAX(1,ceil(h)))];
        [tint lockFocus];
        [src drawInRect:NSMakeRect(0,0,w,h) fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1];
        [[NSColor colorWithSRGBRed:0x32/255. green:0x1D/255. blue:0x16/255. alpha:1] setFill];
        NSRectFillUsingOperation(NSMakeRect(0,0,w,h),NSCompositingOperationSourceIn);
        [tint unlockFocus];
        int rings=rad>6 ? 2 : 1;
        int steps=rad>6 ? 16 : 10;
        for (int rg=1;rg<=rings;rg++) {
            CGFloat rr=rad*rg/rings;
            for (int k=0;k<steps;k++) {
                double ang=k*(2*M_PI/steps);
                [tint drawInRect:NSMakeRect(-w/2+cos(ang)*rr,-h/2+sin(ang)*rr,w,h)
                        fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:alpha];
            }
        }
    }
    [src drawInRect:NSMakeRect(-w/2,-h/2,w,h) fromRect:NSZeroRect
          operation:NSCompositingOperationSourceOver fraction:alpha];
    [NSGraphicsContext restoreGraphicsState];
    NSImage *out=[[NSImage alloc] initWithSize:NSMakeSize(pixels,pixels)];
    [out addRepresentation:rep];
    return out;
}

@implementation PCTiger {
    NSImage *_picture;
    NSPoint _center,_velocity,_previousGoal;
    CFTimeInterval _last, _active, _until, _started, _nextIdle;
    NSInteger _gesture, _lastIdle;
    BOOL _running, _turnBody;
    TigerTail _tail;
    double _gait,_yaw,_bodyYaw,_lastYaw,_lastBodyYaw,_phase,_lastRender,_lastStride,_pace,_gestureStart,_duration;
    NSImage *_still,*_pose;
    int _stillPixels;
    double _stillOutline,_lastOutline,_stillShadow,_lastShadow;
    NSInteger _lastPose;
    BOOL _faceLeft;
    CFTimeInterval _followAfter;
    BOOL _following,_pursuing;
    NSPoint _launch,_landing;
    double _leapStart,_flightTime,_nextLeap,_speed;
}

+ (NSArray<Class> *)companions {
    return @[PCTiger.class,Chinatsu.class,TuxedoCat.class,Shiba.class,RedFox.class,Bunny.class,RedPanda.class,
             MidnightCat.class,GingerCat.class,CaramelBunny.class];
}
+ (NSArray<Class> *)catCoats { return @[TuxedoCat.class, MidnightCat.class, GingerCat.class]; }
+ (NSArray<Class> *)bunnyCoats { return @[Bunny.class, CaramelBunny.class]; }
+ (int)kind { return 0; }
+ (int)coat { return self.kind; }
+ (NSArray *)actionNames {
    return @[@"双爪拖拽",@"拍爪",@"虎跃欢呼",@"打盹",@"挥手",@"眯眼",@"练功伸腰",@"连环虎爪",@"虎拳下劈",@"摇尾巴",@"歪头",@"舔爪子",@"左耳轻抖",@"右耳轻抖"];
}
+ (NSArray *)favorites { return @[@16,@22,@23,@21]; }
+ (NSString *)displayName { return @"橘福福"; }
+ (NSString *)tagline { return @"云岿山元气小师姐，练功摇尾两不误。"; }
+ (NSString *)profile { return @"爱摇尾巴，也爱趁你忙时打个盹。"; }
+ (double)followDelay { return .55; }
+ (double)leaveScale { return 1.50; }
+ (double)chaseSpeed { return 285; }
+ (double)swayPeriod { return 2.40; }
+ (BOOL)canLeap { return NO; }
+ (NSArray<NSNumber *> *)idlePool { return @[@21,@22,@23,@24,@25,@17,@18]; }
+ (NSImage *)pose:(NSInteger)pose phase:(double)phase pixels:(int)pixels {
    double angle=pose==21 ? 2.55 : self.kind && (pose==18 || pose==23 || pose==14) ? -.6 : 0;
    return TigerRenderLook(self.coat,angle,angle,NULL,phase,0,(int)pose,pixels);
}
+ (double)duration:(NSInteger)gesture {
    if (self.kind && gesture>=12 && gesture<=25) {
        static const double times[][14]={
            {1,.45,.75,2.1,.78,.89,1.75,2.35,1.16,1.85,1.25,2.34,.56,.56},
            {.88,.53,.72,1.85,.96,.33,1.19,1.55,1.84,1.22,.98,1.48,.43,.43}
        };
        return times[self.kind==2 ? 1 : 0][gesture-12];
    }
    if (gesture==16) return 1.18;
    if (gesture==19 || gesture==20) return 1.10;
    if (gesture==24 || gesture==25) return .55;
    if (gesture>=21) return gesture==23 ? 1.85 : 1.45;
    return gesture==13 ? .48 : gesture==17 ? .95 : gesture==18 || gesture==15 ? 1.2 : .6;
}

+ (void)useTemporaryStorageForTest {
    customStorageRoot=[NSTemporaryDirectory() stringByAppendingPathComponent:
        [NSString stringWithFormat:@"TigerCursor-SelfTest-%d",getpid()]];
    [NSFileManager.defaultManager removeItemAtPath:customStorageRoot error:nil];
    [NSFileManager.defaultManager createDirectoryAtPath:companionsDir() withIntermediateDirectories:YES attributes:nil error:nil];
}
+ (void)cleanupTemporaryStorage {
    if (!customStorageRoot) return;
    [NSFileManager.defaultManager removeItemAtPath:customStorageRoot error:nil];
    customStorageRoot=nil;
}
+ (NSArray<NSDictionary *> *)customCompanions {
    NSData *raw=[NSData dataWithContentsOfFile:companionsIndexPath()];
    if (!raw.length) return @[];
    id parsed=[NSJSONSerialization JSONObjectWithData:raw options:0 error:nil];
    if (![parsed isKindOfClass:NSArray.class]) return @[];
    NSFileManager *fm=NSFileManager.defaultManager;
    NSString *dir=companionsDir();
    NSMutableArray *valid=[NSMutableArray array];
    for (id item in parsed) {
        if (![item isKindOfClass:NSDictionary.class]) continue;
        NSString *cid=item[@"id"], *name=item[@"name"], *file=item[@"file"];
        if (![cid isKindOfClass:NSString.class] || ![name isKindOfClass:NSString.class] ||
            ![file isKindOfClass:NSString.class] || !cid.length || !file.length) continue;
        if ([file containsString:@"/"] || [file containsString:@".."]) continue;
        if ([fm fileExistsAtPath:[dir stringByAppendingPathComponent:file]]) [valid addObject:item];
    }
    return valid;
}
+ (NSDictionary *)importCustomCompanionFromURL:(NSURL *)url {
    if (!url.isFileURL) return nil;
    NSFileManager *fm=NSFileManager.defaultManager;
    NSDictionary *attrs=[fm attributesOfItemAtPath:url.path error:nil];
    unsigned long long fsize=[attrs[NSFileSize] unsignedLongLongValue];
    if (!fsize || fsize>20*1024*1024) return nil;
    CGImageSourceRef src=CGImageSourceCreateWithURL((__bridge CFURLRef)url,NULL);
    if (!src) return nil;
    size_t count=CGImageSourceGetCount(src);
    CGImageRef first=count ? decodeThumbnail(src,0,288) : NULL;
    CFRelease(src);
    if (!first) return nil;
    CGImageRelease(first);
    NSString *ext=url.pathExtension.lowercaseString;
    NSSet *allowed=[NSSet setWithArray:@[@"png",@"gif",@"webp",@"jpg",@"jpeg",@"tiff",@"heic"]];
    if (![allowed containsObject:ext]) ext=@"png";
    [fm createDirectoryAtPath:companionsDir() withIntermediateDirectories:YES attributes:nil error:nil];
    NSString *cid=[NSString stringWithFormat:@"c-%lld-%04x",(long long)(NSDate.date.timeIntervalSince1970*1000),arc4random_uniform(0x10000)];
    NSString *file=[NSString stringWithFormat:@"%@.%@",cid,ext];
    NSString *dst=[companionsDir() stringByAppendingPathComponent:file];
    if (![fm copyItemAtPath:url.path toPath:dst error:nil]) return nil;
    NSString *rawName=[url.URLByDeletingPathExtension.lastPathComponent stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!rawName.length) rawName=@"自定义角色";
    if (rawName.length>14) rawName=[rawName substringToIndex:14];
    NSDictionary *entry=@{@"id":cid,@"name":rawName,@"file":file};
    NSMutableArray *list=[[self customCompanions] mutableCopy];
    [list addObject:entry];
    NSData *json=[NSJSONSerialization dataWithJSONObject:list options:NSJSONWritingPrettyPrinted error:nil];
    if (!json || ![json writeToFile:companionsIndexPath() atomically:YES]) {
        [fm removeItemAtPath:dst error:nil];
        return nil;
    }
    return entry;
}
+ (BOOL)removeCustomCompanion:(NSString *)customID {
    if (!customID.length) return NO;
    NSMutableArray *list=[[self customCompanions] mutableCopy];
    NSDictionary *found=nil;
    for (NSDictionary *entry in list) if ([entry[@"id"] isEqual:customID]) { found=entry; break; }
    if (!found) return NO;
    [list removeObject:found];
    [NSFileManager.defaultManager removeItemAtPath:[companionsDir() stringByAppendingPathComponent:found[@"file"]] error:nil];
    NSData *json=[NSJSONSerialization dataWithJSONObject:list options:NSJSONWritingPrettyPrinted error:nil];
    return json && [json writeToFile:companionsIndexPath() atomically:YES];
}
+ (NSImage *)customThumbnail:(NSString *)customID pixels:(int)pixels {
    for (NSDictionary *entry in [self customCompanions]) {
        if (![entry[@"id"] isEqual:customID]) continue;
        NSURL *url=[NSURL fileURLWithPath:[companionsDir() stringByAppendingPathComponent:entry[@"file"]]];
        CGImageSourceRef src=CGImageSourceCreateWithURL((__bridge CFURLRef)url,NULL);
        if (!src) return nil;
        CGImageRef img=CGImageSourceGetCount(src) ? decodeThumbnail(src,0,pixels) : NULL;
        CFRelease(src);
        if (!img) return nil;
        NSImage *base=[[NSImage alloc] initWithCGImage:img size:NSMakeSize(CGImageGetWidth(img),CGImageGetHeight(img))];
        CGImageRelease(img);
        return drawCustomSprite(base,pixels,NO,0,0,0,1,1,1);
    }
    return nil;
}
+ (instancetype)companionWithID:(NSString *)identifier {
    if ([identifier hasPrefix:@"custom:"]) {
        NSString *cid=[identifier substringFromIndex:7];
        for (NSDictionary *entry in [self customCompanions]) {
            if ([entry[@"id"] isEqual:cid]) {
                PCCustomPet *pet=[[PCCustomPet alloc] initWithEntry:entry directory:companionsDir()];
                if (pet) return pet;
            }
        }
    }
    Class cls=NSClassFromString(identifier ?: @"");
    if (cls && [self.companions containsObject:cls]) return [cls new];
    return [PCTiger new];
}
+ (NSImage *)customPointerImage {
    NSString *path=customPointerPath();
    if (![NSFileManager.defaultManager fileExistsAtPath:path]) return nil;
    NSImage *im=[[NSImage alloc] initWithContentsOfFile:path];
    return im.valid ? im : nil;
}
+ (BOOL)importCustomPointerFromURL:(NSURL *)url {
    if (!url.isFileURL) return NO;
    NSDictionary *attrs=[NSFileManager.defaultManager attributesOfItemAtPath:url.path error:nil];
    unsigned long long fsize=[attrs[NSFileSize] unsignedLongLongValue];
    if (!fsize || fsize>10*1024*1024) return NO;
    CGImageSourceRef src=CGImageSourceCreateWithURL((__bridge CFURLRef)url,NULL);
    if (!src) return NO;
    CGImageRef img=CGImageSourceGetCount(src) ? decodeThumbnail(src,0,128) : NULL;
    CFRelease(src);
    if (!img) return NO;
    NSBitmapImageRep *rep=[[NSBitmapImageRep alloc] initWithCGImage:img];
    CGImageRelease(img);
    NSData *png=[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
    if (!png.length) return NO;
    [NSFileManager.defaultManager createDirectoryAtPath:storageDir() withIntermediateDirectories:YES attributes:nil error:nil];
    return [png writeToFile:customPointerPath() atomically:YES];
}
+ (void)removeCustomPointer {
    [NSFileManager.defaultManager removeItemAtPath:customPointerPath() error:nil];
}
- (NSString *)customID { return nil; }
- (NSString *)companionID { return NSStringFromClass(self.class); }
- (NSString *)companionName { return [self.class displayName]; }
- (NSString *)companionTagline { return [self.class tagline]; }
- (NSImage *)renderPose:(NSInteger)pose phase:(double)phase pixels:(int)pixels {
    return [self.class pose:pose phase:phase pixels:pixels];
}
- (NSImage *)renderCustomAt:(CFTimeInterval)now pose:(int)pose phase:(double)t stride:(double)stride pixels:(int)pixels {
    return nil;
}
- (BOOL)isAnimatedCustom { return NO; }
- (BOOL)faceLeft { return _faceLeft; }
- (NSImage *)stillForPixels:(int)pixels {
    double ow=TigerOutlineWidth(), sh=TigerShadowStrength();
    if (!_still || _stillPixels!=pixels || fabs(_stillOutline-ow)>1e-4 || fabs(_stillShadow-sh)>1e-4) {
        _still=[self renderPose:0 phase:0 pixels:pixels];
        _stillPixels=pixels;
        _stillOutline=ow;
        _stillShadow=sh;
    }
    return _still;
}
- (NSImage *)portrait {
    return [self stillForPixels:_stage ? 288 : 176];
}

- (void)performGesture:(NSInteger)gesture at:(CFTimeInterval)now {
    _idleGesture=NO;
    _gesture=gesture;
    _gestureStart=now;
    _duration=[self.class duration:gesture];
    _until=now+_duration;
}

// All positions use the host's top-left screen coordinates. Return YES when
// the host can sleep between pointer checks without skipping an action.
- (BOOL)step:(CFTimeInterval)now point:(NSPoint)p bounds:(NSRect)b
       reset:(BOOL)reset buttons:(NSUInteger)buttons scroll:(NSInteger)scroll
        drag:(BOOL)drag size:(NSInteger)size reduced:(BOOL)reduced {
    size=MAX(0,MIN(2,size));
    // Preview stage uses exact 1:1 desktop screen sizes (42 / 58 / 76 pt) so users see true actual size!
    CGFloat side=(CGFloat[]){42,58,76}[size];
    CGFloat half=side/2;
    int kind=self.class.kind;
    BOOL relaxed=_smart && !_stage;
    CGFloat gap=half+(relaxed ? 28 : 7);
    NSPoint target=NSMakePoint(fmin(b.size.width-half,fmax(half,p.x)),
                               p.y>=side+7 ? p.y-half-7 : p.y+half+7);
    if (_stage) target=NSMakePoint(fmin(b.size.width-half,fmax(half,p.x)),fmin(b.size.height-half,fmax(half,p.y)));
    if (reset || !_last) {
        _leapStart=_nextLeap=_speed=0; _gait=0; _followAfter=0; _following=NO;
        _center=target; _active=now; _running=NO; _until=0; _phase=_pace=_lastStride=0;
        _idleGesture=NO; _tailSway=NO; _nextIdle=0;
    }
    // Follow on a radius so a reversal never jumps across the pointer.
    if (!_stage && !reset && _last) {
        double vx=p.x-_center.x,vy=p.y-_center.y;
        double len=hypot(vx,vy);
        if (len>0.01) {
            target.x=p.x-vx*gap/len;
            target.y=p.y-vy*gap/len;
            target.x=fmin(b.size.width-half,fmax(half,target.x));
            target.y=fmin(b.size.height-half,fmax(half,target.y));
        }
    }
    // Separate the departure radius from the stopping distance. A brief
    // excursion that returns before the deadline never starts a chase.
    if (relaxed && !reset && _last) {
        double range=hypot(p.x-_center.x,p.y-_center.y);
        double leave=gap+side*[self.class leaveScale];
        if (drag || range<=gap+9 || (!_following && range<leave)) {
            _followAfter=0; _following=NO;
        } else if (!_following) {
            if (!_followAfter) _followAfter=now+[self.class followDelay];
            _following=now>=_followAfter;
        }
        if (!_following) target=_center;
    }
    double dx=target.x-_center.x, dy=target.y-_center.y, distance=hypot(dx,dy);
    // Keep feet planted for fine pointing. Once walking, leave a smaller
    // gap so slow continuous travel still advances the gait.
    double margin=_running || (relaxed && _following) ? 1.5 : 10;
    BOOL moving=distance>margin+.001;
    double dt=fmin(.05,fmax(0,now-_last));
    // Never pay back time spent sleeping with a large first step.
    if (moving && !_pursuing) dt=fmin(dt,1./60);
    double vx=p.x-_center.x,vy=p.y-_center.y;
    // Resolve the jump on the ground plane, adding the vertical arc only
    // to the window. The shadow-free position remains the pursuit anchor.
    if (drag || reduced) _leapStart=0;
    if ([self.class canLeap] && !_stage && !_leapStart && !reset && !reduced && !drag &&
        now>=_nextLeap && distance>fmax(225,side*4.4)) {
        _leapStart=now; _launch=_center; _landing=target;
        _flightTime=fmin(.56,(kind==3 ? .20 : .23)+distance/2400.);
        _nextLeap=now+_flightTime+(kind==3 ? .42 : .48);
        _speed=_gait=_until=0; _idleGesture=NO;
    }
    double lift=0, jumpPhase=0;
    BOOL jumping=_leapStart>0;
    if (jumping) {
        double elapsed=now-_leapStart;
        double u=fmax(0,fmin(1,(elapsed-.075)/_flightTime));
        double progress=u*u*(3-2*u);
        _center.x=_launch.x+(_landing.x-_launch.x)*progress;
        _center.y=_launch.y+(_landing.y-_launch.y)*progress;
        lift=fmin(_center.y-half,side*1.12)*4*u*(1-u);
        jumpPhase=M_PI*elapsed/(_flightTime+.155);
        vx=_landing.x-_launch.x; vy=_landing.y-_launch.y;
        moving=NO; _running=NO; _lastStride=0;
        if (elapsed>=_flightTime+.155) { _leapStart=0; jumping=NO; }
    }
    double aim=hypot(vx,vy)>1 ? atan2(vx,vy) : _stage ? 0 : _yaw;
    if (reset || !_last || reduced) {
        _yaw=_bodyYaw=aim;
        _turnBody=NO; _tail=(TigerTail){0};
    }
    double delta=remainder(aim-_yaw,2*M_PI);
    _yaw=remainder(_yaw+delta*(1-exp(-26*dt)),2*M_PI);
    // Use separate start and stop angles so the body stays still near the limit.
    double neck=remainder(_yaw-_bodyYaw,2*M_PI);
    if (fabs(neck)>40*M_PI/180) _turnBody=YES;
    else if (fabs(neck)<8*M_PI/180) _turnBody=NO;
    double turn=(moving || jumping || _turnBody) ? neck*(1-exp(-16*dt)) : 0;
    _bodyYaw=remainder(_bodyYaw+turn,2*M_PI);
    NSPoint before=_center;
    BOOL wasSwinging=_tail.active;
    BOOL turning=(fabs(delta)>.012 || _turnBody);
    if (moving) {
        if (!_running) { _started=now; _speed=0; }

        if (reduced) {
            _center=target;
        } else {
            // Adapted from PawCursor's src/Pursuit.cs: interpolate the goal
            // and damp chase velocity in substeps no longer than 6 ms.
            int steps=MAX(1,(int)ceil(dt/.006));
            double h=dt/steps;
            if (!_pursuing) _previousGoal=target;
            for (int k=1;k<=steps;k++) {
                double u=(double)k/steps;
                double x=_previousGoal.x+(target.x-_previousGoal.x)*u-_center.x;
                double y=_previousGoal.y+(target.y-_previousGoal.y)*u-_center.y;
                double d=hypot(x,y);
                if (d<.001) break;
                double cap=relaxed ? fmin(1350,[self.class chaseSpeed]+2.5*d) : 2800;
                double speed=fmin(cap,14*d);
                double gain=1-exp(-(relaxed?19:29)*h);
                _velocity.x+=(x*speed/d-_velocity.x)*gain;
                _velocity.y+=(y*speed/d-_velocity.y)*gain;
                double excess=(_velocity.x*x+_velocity.y*y)/d-15*d;
                if (excess>0) {
                    _velocity.x-=x*excess/d; _velocity.y-=y*excess/d;
                }
                _center.x=fmin(b.size.width-half,fmax(half,_center.x+h*_velocity.x));
                _center.y=fmin(b.size.height-half,fmax(half,_center.y+h*_velocity.y));
            }
        }
        double travel=hypot(_center.x-before.x,_center.y-before.y);
        // Speed in body lengths per second. Longer strides absorb some of
        // a sprint, while the cadence continues to rise without clipping.
        double speed=travel/(side*fmax(dt,.001));
        _speed+=(speed-_speed)*(1-exp(-23*dt));
        double length=kind==1?.53:kind==2?.49:.46;
        double maxCycles=kind==1?5.9:kind==2?6.4:5.6;
        double cycles=speed/(length+_speed/maxCycles);
        _phase=fmod(_phase+2*M_PI*fmin(cycles*dt,.20),2*M_PI);
        _pace=.42+.58*_speed/(_speed+3.8);
        _lastStride=now;
    }
    _previousGoal=target;
    _pursuing=moving && !reduced;
    if (!_pursuing) _velocity=NSZeroPoint;
    if (!reduced && (moving || turn || wasSwinging || _running)) {
        CGPoint travel=CGPointMake((_center.x-before.x)/side,(_center.y-before.y)/side);
        TigerTailStep(&_tail,dt,turn,travel,_bodyYaw);
    }
    // Bridge sparse mouse events, then settle both feet before sleeping.
    _running=moving || (_running && !reduced && now-_lastStride<.13);
    // Keep click & scroll gestures responsive even in smart-follow mode!
    if (relaxed && hypot(vx,vy)>gap+side) { drag=NO; }
    BOOL input=jumping || moving || turning || drag || buttons || scroll;
    if (input || reduced) {
        if (_idleGesture) _until=0;
        _idleGesture=NO;
        _nextIdle=0;
    }
    if (input) _active=now;
    if (buttons) [self performGesture:(buttons&1) ? 13 : (buttons&2) ? 16 : 14 at:now];
    else if (scroll && now>=_until) [self performGesture:scroll<0 ? 19 : 20 at:now];
    if (!input && !reduced && now>=_until) {
        _idleGesture=NO;
        if (!_nextIdle) _nextIdle=_active+2.5+arc4random_uniform(2001)/1000.;
        // Leave the last two seconds free so an action never runs into sleep.
        if (now>=_nextIdle && now-_active<16) {
            NSArray<NSNumber *> *choices=[self.class idlePool];
            NSInteger maxCount=(NSInteger)choices.count;
            NSInteger count=_nextIdle-_active<5 ? MIN(5,maxCount) : maxCount;
            NSInteger pick;
            do { pick=choices[arc4random_uniform((uint32_t)count)].integerValue; } while (pick==_lastIdle && count>1);
            [self performGesture:pick at:now];
            _lastIdle=pick;
            _idleGesture=YES;
            _nextIdle=_until+3+arc4random_uniform(2501)/1000.;
        }
    }
    // Reuse the 20 Hz idle timer. Fade out before sleep or on renewed input.
    double rest=now-_active;
    BOOL wasSwaying=_tailSway;
    _tailSway=!reduced && rest>=.8 && rest<18;
    double amp=_tailSway ? fmin(1,fmin((rest-.8)*2,18-rest)) : 0;
    if (now<_until && _gesture==21) amp*=1-sin(M_PI*(now-_gestureStart)/_duration);
    double period=[self.class swayPeriod];
    double beat=fmod(now,period)*(2*M_PI/period);
    simd_float2 targetSway=1.16f*amp*(simd_float2){sin(beat),cos(beat)};
    _tail.sway+=(targetSway-_tail.sway)*(float)(1-exp(-15*dt));
    if (reduced || (!_tailSway && simd_length_squared(_tail.sway)<.0001f))
        _tail.sway=(simd_float2){0,0};
    else _tailSway=YES;
    _last=now;
    int pose=jumping ? 26 : drag ? 12 : now<_until ? (int)_gesture : now-_active>18 ? 15 : 0;
    BOOL curling=pose==15 && now>=_until && rest<18.65 && !reduced;
    if (kind) {
        double speed=moving && !reduced ? _pace : 0;
        _gait+=fmax(-dt*5,fmin(dt*7,speed-_gait));
    }
    BOOL gesture=pose && (pose!=15 || now<_until) && !reduced;
    BOOL animate=(_running || _gait>.001) && !reduced;
    NSInteger key=pose ? pose : animate ? 1 : 0;
    double interval=_idleGesture ? .041 : 0;
    if (fabs(vx)>4) _faceLeft=vx<0;
    BOOL custom=self.customID!=nil;
    BOOL animCustom=self.isAnimatedCustom && !reduced;
    BOOL angleChanged=reduced && (fabs(remainder(_yaw-_lastYaw,2*M_PI))>.005 ||
                                  fabs(remainder(_bodyYaw-_lastBodyYaw,2*M_PI))>.005);
    double ow=TigerOutlineWidth(), sh=TigerShadowStrength();
    BOOL visualChanged=fabs(_lastOutline-ow)>1e-4 || fabs(_lastShadow-sh)>1e-4;
    int pixels=_stage ? 288 : (int)fmax(96,side*2);
    if (!_pose || reset || visualChanged || _lastPose!=key || wasSwaying!=_tailSway || angleChanged ||
        (_tailSway && now-_lastRender>=.045) || (wasSwinging && !_tail.active) ||
        (animCustom && now-_lastRender>=.033) ||
        ((animate || gesture || curling || turning || _tail.active) && now-_lastRender>=interval)) {
        _lastPose=key;
        _lastOutline=ow;
        _lastShadow=sh;
        _lastRender=now;
        _lastYaw=_yaw;
        _lastBodyYaw=_bodyYaw;
        if (custom) {
            double stride=animate && !pose ? _pace*fmin(1,(_lastStride+.13-now)/.08) : 0;
            double t=pose==12 ? now*8 : gesture ? M_PI*fmax(0,now-_gestureStart)/_duration : M_PI_2;
            _pose=[self renderCustomAt:now pose:pose phase:pose ? t : _phase stride:stride pixels:pixels];
        } else if (!animate && !pose && !_tail.active && !_tailSway && fabs(_yaw)<.01 && fabs(_bodyYaw)<.01)
            _pose=[self stillForPixels:pixels];
        else {
            double stride=animate && !pose ? _pace*fmin(1,(_lastStride+.13-now)/.08) : 0;
            if (kind && animate && !pose) stride=_gait;
            double t=pose==12 ? (kind ? M_PI_2 : now*8) : gesture ? M_PI*fmax(0,now-_gestureStart)/_duration : M_PI_2;
            if (jumping) t=jumpPhase;
            if (curling) t=M_PI_2*(rest-18)/.65;
            double head=_yaw;
            if (pose==23 && kind!=2) head+=remainder(_bodyYaw-_yaw,2*M_PI)*fmin(1,1.65*sin(t));
            _pose=TigerRenderLook(self.class.coat,_bodyYaw,head,&_tail,pose ? t : _phase,stride,pose,pixels);
        }
    }
    _picture=_pose;
    double scale=_stage ? 2 : 1;
    _rect=NSMakeRect(NSMinX(b)+round((_center.x-half)*scale)/scale,
                     NSMaxY(b)-round((_center.y-half-lift)*scale)/scale-side,side,side);
    return !animCustom && !jumping && !animate && !_running && !turning && !_tail.active && !drag && (_idleGesture || now>=_until);
}
@end

@implementation Chinatsu
+ (int)kind { return 0; }
+ (int)coat { return 9; }
+ (double)followDelay { return .48; }
+ (double)leaveScale { return 1.38; }
+ (double)chaseSpeed { return 305; }
+ (double)swayPeriod { return 1.95; }
+ (NSArray<NSNumber *> *)idlePool { return @[@19,@22,@23,@25,@17,@21,@18]; }
+ (NSArray *)actionNames {
    return @[@"紧抓不放",@"敲节拍",@"舞台比心跳",@"抱膝缩一团",@"偶像挥手",@"害羞躲闪",@"作曲伸懒腰",@"弹空气键盘",@"打Call应援",@"转圈甩马尾",@"歪头找灵感",@"社恐捂脸",@"拨弄发夹",@"扑扇羽翼"];
}
+ (NSArray *)favorites { return @[@16,@14,@23,@19]; }
+ (NSString *)displayName { return @"千夏"; }
+ (NSString *)tagline { return @"妄想天使的社恐作曲家，弹琴捂脸营业样样行！"; }
+ (double)duration:(NSInteger)gesture {
    if (gesture==19 || gesture==20) return 1.45; // air-keyboard & glowstick cheer rhythm
    if (gesture==23) return 1.65;                // panicked face-cover shiver
    if (gesture==25) return .82;                 // double wing-flap showcase
    if (gesture==14) return .78;                 // idol stage jump
    return [super duration:gesture];
}
+ (NSImage *)pose:(NSInteger)pose phase:(double)phase pixels:(int)pixels {
    double angle=(pose==21) ? 2.25 : (pose==25 ? -2.35 : pose==14 ? -.18 : 0);
    return TigerRenderLook(self.coat,angle,angle,NULL,phase,0,(int)pose,pixels);
}
@end

@implementation TuxedoCat
+ (int)kind { return 1; }
+ (double)followDelay { return .78; }
+ (double)leaveScale { return 1.95; }
+ (double)chaseSpeed { return 275; }
+ (double)swayPeriod { return 3.60; }
+ (BOOL)canLeap { return YES; }
+ (NSArray<NSNumber *> *)idlePool { return @[@19,@23,@17,@24,@25,@18,@21]; }
+ (NSArray *)actionNames {
    return @[@"抱住",@"轻拍",@"伏击扑跳",@"揣手打盹",@"招财爪",@"慢眨眼",@"弓背伸腰",@"踩奶",@"扑抓",@"甩尾尖",@"侧耳听",@"洗脸",@"左耳轻抖",@"右耳轻抖"];
}
+ (NSArray *)favorites { return @[@19,@23,@14,@17]; }
+ (NSString *)displayName { return @"芝麻"; }
+ (NSString *)tagline { return @"喜欢踩奶、洗脸，盯准了才会伏击扑上来。"; }
@end
@implementation Shiba
+ (int)kind { return 2; }
+ (double)followDelay { return .36; }
+ (double)leaveScale { return 1.16; }
+ (double)chaseSpeed { return 355; }
+ (double)swayPeriod { return 1.10; }
+ (NSArray<NSNumber *> *)idlePool { return @[@20,@22,@23,@21,@18,@24,@25]; }
+ (NSArray *)actionNames {
    return @[@"抬前爪",@"击掌",@"跃起",@"趴下休息",@"握手",@"眨眼",@"邀玩鞠躬",@"刨地",@"吐舌喘气",@"摇卷尾",@"歪头听",@"低头嗅闻",@"左耳动动",@"右耳动动"];
}
+ (NSArray *)favorites { return @[@18,@16,@23,@20]; }
+ (NSString *)displayName { return @"年糕"; }
+ (NSString *)tagline { return @"最粘人的柴柴，先嗅一嗅再摇卷尾邀你玩。"; }
@end

@implementation MidnightCat
+ (int)coat { return 3; }
+ (double)followDelay { return .72; }
+ (double)leaveScale { return 1.85; }
+ (double)chaseSpeed { return 295; }
+ (NSArray<NSNumber *> *)idlePool { return @[@21,@22,@24,@25,@20,@17,@18]; }
+ (NSString *)displayName { return @"墨团"; }
+ (NSString *)tagline { return @"敏捷夜行小黑猫，尾尖一动就准备飞扑。"; }
+ (NSArray *)favorites { return @[@21,@20,@22,@18]; }
@end

@implementation GingerCat
+ (int)coat { return 4; }
+ (double)followDelay { return .86; }
+ (double)leaveScale { return 2.08; }
+ (double)chaseSpeed { return 255; }
+ (double)swayPeriod { return 4.10; }
+ (NSArray<NSNumber *> *)idlePool { return @[@18,@19,@17,@23,@15,@21,@24]; }
+ (NSString *)displayName { return @"橘宝"; }
+ (NSString *)tagline { return @"最懒洋洋的大橘猫，爱伸懒腰踩奶和打盹。"; }
+ (NSArray *)favorites { return @[@18,@19,@16,@15]; }
@end

@implementation RedFox
+ (int)kind { return 3; }
+ (int)coat { return 5; }
+ (double)followDelay { return .44; }
+ (double)leaveScale { return 1.32; }
+ (double)chaseSpeed { return 365; }
+ (double)swayPeriod { return 2.15; }
+ (BOOL)canLeap { return YES; }
+ (NSArray<NSNumber *> *)idlePool { return @[@22,@21,@23,@24,@25,@14,@18]; }
+ (NSArray *)actionNames {
    return @[@"抱爪",@"轻拍",@"雪地跳扑",@"盘尾打盹",@"招手",@"慢眨眼",@"伸懒腰",@"刨雪",@"扑抓",@"甩蓬松大尾",@"机警歪头",@"追踪嗅闻",@"左耳雷达",@"右耳雷达"];
}
+ (NSArray *)favorites { return @[@14,@21,@22,@23]; }
+ (NSString *)displayName { return @"小赤"; }
+ (NSString *)tagline { return @"机警敏捷的小赤狐，会雪地垂直跳扑与大歪头听声。"; }
+ (NSImage *)pose:(NSInteger)pose phase:(double)phase pixels:(int)pixels {
    double angle=pose==21 ? 2.45 : (pose==14 || pose==18 || pose==23) ? -.65 : 0;
    return TigerRenderLook(self.coat,angle,angle,NULL,phase,0,(int)pose,pixels);
}
@end

@implementation Bunny
+ (int)kind { return 4; }
+ (int)coat { return 6; }
+ (double)followDelay { return .50; }
+ (double)leaveScale { return 1.45; }
+ (double)chaseSpeed { return 295; }
+ (double)swayPeriod { return 1.65; }
+ (NSArray<NSNumber *> *)idlePool { return @[@23,@18,@24,@25,@14,@21,@22]; }
+ (NSArray *)actionNames {
    return @[@"抱紧",@"轻拍",@"开心Binky跳",@"团成球睡",@"挥小爪",@"眨眼",@"直立张望",@"刨草",@"开心蹦跶",@"抖毛球尾",@"歪头",@"双爪洗耳朵",@"甩左长耳",@"甩右长耳"];
}
+ (NSArray *)favorites { return @[@18,@14,@23,@24]; }
+ (NSString *)displayName { return @"团子"; }
+ (NSString *)tagline { return @"软萌雪白垂耳兔，会直立张望、洗长耳和扭身蹦跳！"; }
+ (NSImage *)pose:(NSInteger)pose phase:(double)phase pixels:(int)pixels {
    double angle=pose==21 ? 2.55 : pose==18 ? -.32 : pose==23 ? .28 : 0;
    return TigerRenderLook(self.coat,angle,angle,NULL,phase,0,(int)pose,pixels);
}
@end

@implementation CaramelBunny
+ (int)coat { return 7; }
+ (double)followDelay { return .56; }
+ (NSString *)displayName { return @"奶糖"; }
+ (NSString *)tagline { return @"焦糖奶茶垂耳兔，最爱直立张望和甩长耳朵。"; }
+ (NSArray *)favorites { return @[@18,@14,@25,@23]; }
@end

@implementation RedPanda
+ (int)kind { return 5; }
+ (int)coat { return 8; }
+ (double)followDelay { return .62; }
+ (double)leaveScale { return 1.62; }
+ (double)chaseSpeed { return 255; }
+ (double)swayPeriod { return 2.85; }
+ (NSArray<NSNumber *> *)idlePool { return @[@14,@18,@23,@21,@22,@19,@17]; }
+ (NSArray *)actionNames {
    return @[@"抱爪",@"拍爪",@"立正威吓",@"抱尾打盹",@"招手",@"眨眼",@"举爪卖萌",@"双爪拍拍",@"扑抓",@"甩环尾",@"歪头",@"抱环尾贴脸",@"左耳轻抖",@"右耳轻抖"];
}
+ (NSArray *)favorites { return @[@14,@18,@23,@21]; }
+ (NSString *)displayName { return @"栗子"; }
+ (NSString *)tagline { return @"圆耳花尾小熊猫，受惊会高举双爪立正威吓卖萌！"; }
+ (NSImage *)pose:(NSInteger)pose phase:(double)phase pixels:(int)pixels {
    double angle=pose==21 ? 2.45 : (pose==14 || pose==18) ? -.25 : pose==23 ? .48 : 0;
    return TigerRenderLook(self.coat,angle,angle,NULL,phase,0,(int)pose,pixels);
}
@end

@implementation PCCustomPet {
    NSString *_cid, *_cname;
    NSMutableArray<NSImage *> *_frames;
    NSMutableArray<NSNumber *> *_delays;
    double _totalDuration;
}
+ (NSArray *)actionNames {
    return @[@"抓紧",@"轻跳",@"欢呼跳",@"打盹",@"摇摆打招呼",@"眨眼弹性",@"伸展",@"左转一圈",@"右转一圈",@"摇摆",@"歪头",@"开心蹦跳",@"左倾",@"右倾"];
}
+ (NSArray *)favorites { return @[@16,@14,@22,@21]; }
- (instancetype)initWithEntry:(NSDictionary *)entry directory:(NSString *)dir {
    if (!(self=[super init])) return nil;
    _cid=[entry[@"id"] copy];
    _cname=[entry[@"name"] copy];
    _frames=[NSMutableArray array];
    _delays=[NSMutableArray array];
    NSURL *url=[NSURL fileURLWithPath:[dir stringByAppendingPathComponent:entry[@"file"]]];
    CGImageSourceRef src=CGImageSourceCreateWithURL((__bridge CFURLRef)url,NULL);
    if (!src) return nil;
    size_t count=MIN((size_t)60,CGImageSourceGetCount(src));
    for (size_t i=0;i<count;i++) {
        CGImageRef cg=decodeThumbnail(src,i,288);
        if (!cg) continue;
        NSImage *im=[[NSImage alloc] initWithCGImage:cg size:NSMakeSize(CGImageGetWidth(cg),CGImageGetHeight(cg))];
        CGImageRelease(cg);
        [_frames addObject:im];
        double d=count>1 ? frameDelay(src,i) : .1;
        [_delays addObject:@(d)];
        _totalDuration+=d;
    }
    CFRelease(src);
    if (!_frames.count) return nil;
    return self;
}
- (NSString *)customID { return _cid; }
- (NSString *)companionID { return [@"custom:" stringByAppendingString:_cid]; }
- (NSString *)companionName { return _cname ?: @"自定义角色"; }
- (NSString *)companionTagline { return _frames.count>1 ? @"自定义动图伙伴，跟随指针并响应点击。" : @"自定义图片伙伴，跟随指针并响应点击。"; }
- (BOOL)isAnimatedCustom { return _frames.count>1; }
- (NSImage *)frameAt:(CFTimeInterval)now {
    if (_frames.count<=1 || _totalDuration<=0) return _frames.firstObject;
    double t=fmod(now,_totalDuration), acc=0;
    for (NSUInteger i=0;i<_frames.count;i++) {
        acc+=_delays[i].doubleValue;
        if (t<=acc) return _frames[i];
    }
    return _frames.lastObject;
}
- (NSImage *)renderPose:(NSInteger)pose phase:(double)phase pixels:(int)pixels {
    return [self renderCustomAt:0 pose:(int)pose phase:phase stride:0 pixels:pixels];
}
- (NSImage *)renderCustomAt:(CFTimeInterval)now pose:(int)pose phase:(double)t stride:(double)stride pixels:(int)pixels {
    double q=pose ? fmax(0,sin(t)) : 0;
    double tx=0, ty=0, angle=0, sx=1, sy=1, alpha=1;
    if (stride>0) {
        ty=.065*stride*fabs(sin(t));
        angle=.09*stride*sin(t);
    } else if (!pose && self.tailSway) {
        double breathe=sin(now*2.6);
        sx=1+.025*breathe; sy=1-.025*breathe;
        angle=.035*sin(now*1.9);
    }
    switch (pose) {
        case 12: ty=.05+.025*sin(t); sx=.94; sy=1.08; break;
        case 13: ty=.09*q; sx=1-.06*q; sy=1+.08*q; break;
        case 14: ty=.14*q; sx=1-.08*q; sy=1+.11*q; angle=.12*sin(t*3)*q; break;
        case 15: ty=-.05; angle=-.18; sx=1.05; sy=.92; alpha=.86; break;
        case 16: angle=.22*sin(t*5)*q; ty=.05*q; break;
        case 17: sx=1+.09*q; sy=1-.10*q; break;
        case 18: sx=1-.10*q; sy=1+.15*q; ty=.05*q; break;
        case 19: angle=t*2; break;
        case 20: angle=-t*2; break;
        case 21: angle=.18*sin(t*4)*q; tx=.04*sin(t*4)*q; break;
        case 22: angle=.24*q; break;
        case 23: ty=.09*fabs(sin(t*3))*q; break;
        case 24: angle=-.16*q; break;
        case 25: angle=.16*q; break;
    }
    return drawCustomSprite([self frameAt:now],pixels,self.faceLeft && !self.stage,tx,ty,angle,sx,sy,alpha);
}
@end
