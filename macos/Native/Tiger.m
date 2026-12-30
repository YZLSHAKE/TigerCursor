#import "Tiger.h"
#import "TigerMesh.h"

@implementation PCTiger {
    NSImage *_frames[16], *_right[4];
    NSPoint _center;
    CFTimeInterval _last, _active, _until, _started, _nextIdle;
    NSInteger _row, _gesture, _lastIdle;
    BOOL _flip, _running, _turnBody;
    TigerTail _tail;
    double _yaw,_bodyYaw,_lastYaw,_lastBodyYaw,_phase,_lastRender,_lastStride,_pace,_gestureStart,_duration;
    NSImage *_still,*_desktopStill,*_stageStill,*_pose;
    NSInteger _lastPose;
}

- (void)setFlat:(BOOL)flat {
    _flat=flat;
    if (!flat || _frames[0]) return;
    // Decode the 2D atlas only when that style is selected.
    _flat=NO;
    NSURL *url=[NSBundle.mainBundle URLForResource:@"Tiger" withExtension:@"png"];
    if (!url) return;
    NSImage *sheet=[[NSImage alloc] initWithContentsOfURL:url];
    CGImageRef atlas=[sheet CGImageForProposedRect:NULL context:nil hints:nil];
    if (!atlas || CGImageGetWidth(atlas)!=512 || CGImageGetHeight(atlas)!=512) return;
    for (int i=0;i<16;i++) {
        CGImageRef tile=CGImageCreateWithImageInRect(atlas,CGRectMake(i%4*128,i/4*128,128,128));
        _frames[i]=[[NSImage alloc] initWithCGImage:tile size:NSMakeSize(64,64)];
        CGImageRelease(tile);
        if (i>=8 && i<12) {
            NSImage *left=_frames[i];
            _right[i-8]=[NSImage imageWithSize:left.size flipped:NO drawingHandler:^BOOL(NSRect rect) {
                NSAffineTransform *mirror=[NSAffineTransform transform];
                [mirror translateXBy:rect.size.width yBy:0];
                [mirror scaleXBy:-1 yBy:1];
                [mirror concat];
                [left drawInRect:rect];
                return YES;
            }];
        }
    }
    _flat=YES;
}

- (NSImage *)portrait {
    if (_flat) return _frames[0];
    if (!_still) _still=TigerRender(0,0,0,0,176);
    return _still;
}
- (void)reset {
    _last=0;
    _pose=nil;
}

- (void)performGesture:(NSInteger)gesture at:(CFTimeInterval)now {
    _idleGesture=NO;
    _gesture=gesture;
    _gestureStart=now;
    _duration=gesture==13 ? .34 : gesture==17 ? .16 : gesture==18 || gesture==15 ? 1.2 : .6;
    if (gesture==24 || gesture==25) _duration=.55;
    else if (gesture>=21) _duration=gesture==23 ? 1.85 : 1.45;
    _until=now+_duration;
}

// All positions use the host's top-left screen coordinates. Return YES when
// the host can sleep between pointer checks without skipping an action.
- (BOOL)step:(CFTimeInterval)now point:(NSPoint)p bounds:(NSRect)b
       reset:(BOOL)reset buttons:(NSUInteger)buttons scroll:(NSInteger)scroll
        drag:(BOOL)drag size:(NSInteger)size reduced:(BOOL)reduced canvas:(PCCanvas *)canvas {
    size=MAX(0,MIN(2,size));
    CGFloat side=(CGFloat[]){42,58,76}[size];
    if (canvas.stage) side=(CGFloat[]){112,154,194}[size];
    CGFloat half=side/2;
    NSPoint target=NSMakePoint(p.x+half+7,p.y+half+5);
    if (target.x+half>b.size.width) target.x=p.x-half-7;
    if (target.y+half>b.size.height) target.y=p.y-half-5;
    if (!_flat && !canvas.stage) {
        target.x=MIN(b.size.width-half,MAX(half,p.x));
        target.y=p.y>=side+7 ? p.y-half-7 : p.y+half+7;
    }
    if (canvas.stage) {
        target.x=MIN(b.size.width-half,MAX(half,p.x));
        target.y=MIN(b.size.height-half,MAX(half,p.y));
    }
    if (reset || !_last) {
        _center=target; _active=now; _row=0; _running=NO; _until=0; _phase=_pace=_lastStride=0;
        _idleGesture=NO; _tailSway=NO; _nextIdle=0;
    }
    // Follow on a radius so a reversal never jumps across the pointer.
    if (!_flat && !canvas.stage && !reset && _last) {
        double vx=p.x-_center.x,vy=p.y-_center.y;
        double len=hypot(vx,vy);
        if (len>0.01) {
            target.x=p.x-vx*(half+7)/len;
            target.y=p.y-vy*(half+7)/len;
            target.x=fmin(b.size.width-half,fmax(half,target.x));
            target.y=fmin(b.size.height-half,fmax(half,target.y));
        }
    }
    double dx=target.x-_center.x, dy=target.y-_center.y, distance=hypot(dx,dy);
    // Keep feet planted for fine pointing. Once walking, leave a smaller
    // gap so slow continuous travel still advances the gait.
    double margin=_flat ? 0 : _running ? 4 : 10;
    BOOL moving=distance>margin+.001;
    double dt=fmin(.05,fmax(0,now-_last));
    double vx=canvas.stage ? dx : p.x-_center.x,vy=canvas.stage ? dy : p.y-_center.y;
    double aim=hypot(vx,vy)>1 ? atan2(vx,vy) : _yaw;
    if (canvas.stage && NSEqualPoints(p,NSMakePoint(NSMidX(b),NSMidY(b)))) aim=0;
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
    double turn=(moving || _turnBody) ? neck*(1-exp(-16*dt)) : 0;
    _bodyYaw=remainder(_bodyYaw+turn,2*M_PI);
    NSPoint before=_center;
    BOOL wasSwinging=_tail.active;
    BOOL turning=!_flat && (fabs(delta)>.012 || _turnBody);
    if (moving) {
        if (!_running) _started=now;
        _row=fabs(dx)>fabs(dy) ? 2 : dy<0 ? 1 : 0;
        _flip=dx>0;

        double step=reduced ? 1 : fmin(1,1-exp(-14*dt)+90*dt/distance);
        // Advance by actual travel, even for sub-point movements.
        double travel=fmin(distance*step,distance-(_flat ? 0 : 4));
        _phase=fmod(_phase+fmin(22*dt,travel*2*M_PI/(side*.42)),2*M_PI);
        _pace=fmin(1,.48+travel/(side*fmax(dt,.001)*4));
        _lastStride=now;
        _center.x+=dx*travel/distance; _center.y+=dy*travel/distance;
    }
    if (!_flat && !reduced && (moving || turn || wasSwinging || _running)) {
        CGPoint travel=CGPointMake((_center.x-before.x)/side,(_center.y-before.y)/side);
        TigerTailStep(&_tail,dt,turn,travel,_bodyYaw);
    }
    // Bridge sparse mouse events, then settle both feet before sleeping.
    _running=moving || (_running && !reduced && now-_lastStride<.13);
    if (!_running) _row=0;
    BOOL input=moving || turning || drag || buttons || scroll;
    if (input || reduced || _flat) {
        if (_idleGesture) _until=0;
        _idleGesture=NO;
        _nextIdle=0;
    }
    if (input) _active=now;
    if (buttons) [self performGesture:(buttons&1) ? 13 : (buttons&2) ? 16 : 14 at:now];
    else if (scroll && now>=_until) [self performGesture:scroll<0 ? 19 : 20 at:now];
    if (!input && !_flat && !reduced && now>=_until) {
        _idleGesture=NO;
        if (!_nextIdle) _nextIdle=_active+2.5+arc4random_uniform(2001)/1000.;
        // Leave the last two seconds free so an action never runs into sleep.
        if (now>=_nextIdle && now-_active<16) {
            NSInteger choices[]={21,22,23,24,25,17,18};
            NSInteger count=_nextIdle-_active<5 ? 5 : 7;
            NSInteger pick;
            do { pick=choices[arc4random_uniform((uint32_t)count)]; } while (pick==_lastIdle);
            [self performGesture:pick at:now];
            _lastIdle=pick;
            _idleGesture=YES;
            _nextIdle=_until+3+arc4random_uniform(2501)/1000.;
        }
    }
    // Reuse the 20 Hz idle timer. Fade out before sleep or on renewed input.
    double rest=now-_active;
    BOOL wasSwaying=_tailSway;
    _tailSway=!_flat && !reduced && rest>=.8 && rest<18;
    double amp=_tailSway ? fmin(1,fmin((rest-.8)*2,18-rest)) : 0;
    if (now<_until && _gesture==21) amp*=1-sin(M_PI*(now-_gestureStart)/_duration);
    double beat=fmod(now,2.4)*(2*M_PI/2.4);
    simd_float2 targetSway=1.16f*amp*(simd_float2){sin(beat),cos(beat)};
    _tail.sway+=(targetSway-_tail.sway)*(float)(1-exp(-15*dt));
    if (reduced || _flat || (!_tailSway && simd_length_squared(_tail.sway)<.0001f))
        _tail.sway=(simd_float2){0,0};
    else _tailSway=YES;
    _last=now;
    NSInteger phase=(NSInteger)((now-_started)*13)%4;
    NSInteger frame=_row*4+(_running && !reduced ? (int[]){1,2,3,2}[phase] : 0);
    if (drag) frame=12;
    else if (now<_until) frame=_gesture>15 ? 14 : _gesture;
    else if (now-_active>18) frame=15;
    NSImage *image=frame>=8 && frame<12 && _flip ? _right[frame-8] : _frames[frame];
    if (!_flat) {
        int pose=drag ? 12 : now<_until ? (int)_gesture : frame==15 ? 15 : 0;
        BOOL gesture=pose && pose!=15 && !reduced;
        BOOL animate=_running && !reduced;
        NSInteger key=pose ? pose : animate ? 1 : 0;
        // Match automatic studio gestures to the desktop idle cadence.
        double interval=canvas.stage && _idleGesture ? .045 : .015;
        BOOL angleChanged=reduced && (fabs(remainder(_yaw-_lastYaw,2*M_PI))>.005 ||
                                      fabs(remainder(_bodyYaw-_lastBodyYaw,2*M_PI))>.005);
        if (!_pose || reset || _lastPose!=key || wasSwaying!=_tailSway || angleChanged ||
            (_tailSway && now-_lastRender>=.045) || (wasSwinging && !_tail.active) ||
            ((animate || gesture || turning || _tail.active) && now-_lastRender>=interval)) {
            _lastPose=key;
            _lastRender=now;
            _lastYaw=_yaw;
            _lastBodyYaw=_bodyYaw;
            if (!animate && !pose && !_tail.active && !_tailSway && fabs(_yaw)<.01 && fabs(_bodyYaw)<.01) {
                if (canvas.stage) {
                    if (!_stageStill) _stageStill=TigerRender(0,0,0,0,288);
                    _pose=_stageStill;
                } else {
                    if (!_desktopStill) _desktopStill=TigerRender(0,0,0,0,144);
                    _pose=_desktopStill;
                }
            } else {
                double stride=animate && !pose ? _pace*fmin(1,(_lastStride+.13-now)/.08) : 0;
                double t=pose==12 ? now*8 : gesture ? M_PI*fmax(0,now-_gestureStart)/_duration : M_PI_2;
                double head=_yaw;
                if (pose==23) head+=remainder(_bodyYaw-_yaw,2*M_PI)*fmin(1,1.65*sin(t));
                _pose=TigerRenderLook(_bodyYaw,head,&_tail,pose ? t : _phase,stride,pose,canvas.stage ? 288:144);
            }
        }
        image=_pose;
    }
    NSRect rect=NSMakeRect(round(_center.x-half),round(_center.y-half),side,side);
    if (canvas.picture!=image || (canvas.stage && !NSEqualRects(canvas.spriteRect,rect))) {
        canvas.picture=image;
        if (canvas.stage) canvas.spriteRect=rect;
        canvas.needsDisplay=YES;
    }
    if (!canvas.stage) {
        rect.origin.x+=NSMinX(b);
        rect.origin.y=NSMaxY(b)-NSMaxY(rect);
        [(PCOverlay *)canvas.window displayAt:rect opacity:1];
    }
    return !_running && !turning && !_tail.active && !drag && (_idleGesture || now>=_until);
}
@end
