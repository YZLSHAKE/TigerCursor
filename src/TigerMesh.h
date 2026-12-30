#import <AppKit/AppKit.h>
#import <simd/simd.h>
typedef struct {
    simd_float2 angle[3], speed[3], velocity;
    simd_float2 sway;
    BOOL active;
} TigerTail;
void TigerTailStep(TigerTail *tail, double dt, double turn, CGPoint travel, double yaw);
// Character outline thickness: 0.0 (无) .. 1.0 (超粗), default 0.35
void TigerSetOutlineWidth(double width);
double TigerOutlineWidth(void);
// Character ground shadow strength: 0.0 (无) .. 1.0 (浓), default 0.65
void TigerSetShadowStrength(double strength);
double TigerShadowStrength(void);
NSImage *TigerRenderLook(int kind, double bodyYaw, double headYaw, const TigerTail *tail, double stride, double run, int action, int pixels);
