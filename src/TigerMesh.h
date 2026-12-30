#import <AppKit/AppKit.h>
#import <simd/simd.h>
typedef struct {
    simd_float2 angle[3], speed[3], velocity;
    simd_float2 sway;
    BOOL active;
} TigerTail;
void TigerTailStep(TigerTail *tail, double dt, double turn, CGPoint travel, double yaw);
NSImage *TigerRenderLook(int kind, double bodyYaw, double headYaw, const TigerTail *tail, double stride, double run, int action, int pixels);
