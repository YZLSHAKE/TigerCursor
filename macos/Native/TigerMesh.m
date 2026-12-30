#import "TigerMesh.h"
#import <simd/simd.h>
// Small orthographic Z-buffer. Camera looks down onto +Y-up model, +Z forward.
typedef simd_float3 V;
#define P(x,y,z) ((V){x,y,z})
typedef struct { float *depth; uint32_t *pixel; int n,minX,maxX,minY,maxY; float cs,sn,bob,tiltSin,tiltCos; } Scene;
enum { gold=0xFFC656, light=0xFFE093, cream=0xFFF1DA, brown=0x914826, ink=0x382328,
       navy=0x423965, dark=0x383444, skin=0xFFE4D3, pink=0xFFAC9A, gray=0x746676 };
static V project(Scene *s,V v) {
    if (s->tiltSin) {
        float y=v.y-1.86f;
        v=P(v.x*s->tiltCos-y*s->tiltSin,1.86f+v.x*s->tiltSin+y*s->tiltCos,v.z);
    }
    float x=v.x*s->cs+v.z*s->sn, z=v.z*s->cs-v.x*s->sn, y=v.y-1.88+s->bob;
    return P(s->n*(.5f+x*.214f),s->n*(.5f-(.891f*y-.454f*z)*.214f),.454f*y+.891f*z);
}
static uint32_t shade(int c,float l) {
    int r=(c>>16)*l,g=(c>>8&255)*l,b=(c&255)*l;
    return 0xff000000u|(b<<16)|(g<<8)|r;
}
#ifdef TIGER_EXPORT
extern void exportFace(V a,V b,V c,int color);
#endif
static void face(Scene *s,V a,V b,V c,int color) {
#ifdef TIGER_EXPORT
    exportFace(a,b,c,color); return;
#endif
    V u=b-a,v=c-a;
    float det=u.x*v.y-u.y*v.x;
    if (fabsf(det)<.001f) return;
    // Only rasterize pixel centers within the triangle's bounds. Allow the
    // same edge tolerance as the barycentric test below.
    float pad=.0021f*fmaxf(simd_reduce_max(simd_abs(u)),simd_reduce_max(simd_abs(v)));
    int n=s->n;
    int l=MAX(0,(int)ceilf(MIN(a.x,MIN(b.x,c.x))-.5f-pad));
    int r=MIN(n-1,(int)floorf(MAX(a.x,MAX(b.x,c.x))-.5f+pad));
    if (l>r) return;
    int t=MAX(0,(int)ceilf(MIN(a.y,MIN(b.y,c.y))-.5f-pad));
    int d=MIN(n-1,(int)floorf(MAX(a.y,MAX(b.y,c.y))-.5f+pad));
    if (t>d) return;
    if (l<s->minX) s->minX=l;
    if (r>s->maxX) s->maxX=r;
    if (t<s->minY) s->minY=t;
    if (d>s->maxY) s->maxY=d;
    float inv=1/det;
    float dhdx=v.y*inv, dhdy=-v.x*inv;
    float dkdx=-u.y*inv, dkdy=u.x*inv;
    float dzdx=dhdx*u.z+dkdx*v.z, dzdy=dhdy*u.z+dkdy*v.z;
    float X0=l+.5f-a.x, Y0=t+.5f-a.y;
    float hRow=(X0*v.y-Y0*v.x)*inv, kRow=(Y0*u.x-X0*u.y)*inv;
    float zRow=a.z+hRow*u.z+kRow*v.z;
    float *dp=s->depth+t*n;
    uint32_t *pp=s->pixel+t*n;
    for (int y=t;y<=d;y++,hRow+=dhdy,kRow+=dkdy,zRow+=dzdy,dp+=n,pp+=n) {
        float h=hRow, k=kRow, z=zRow;
        BOOL hit=NO;
        for (int x=l;x<=r;x++,h+=dhdx,k+=dkdx,z+=dzdx) {
            if (h<-.001f || k<-.001f || h+k>1.001f) {
                if (hit) break;
                continue;
            }
            hit=YES;
            if (z>dp[x]) { dp[x]=z; pp[x]=(uint32_t)color; }
        }
    }
}
// Sweep elliptical rings along a strand, limb or rounded form.
typedef struct { V p; float w,h; int color; } Ring;
static simd_float2 unitCircle[25][24];
static simd_float2 latTable[15][15];
static void initTables(void) {
    static dispatch_once_t once;
    dispatch_once(&once,^{
        for(int n=3;n<=24;n++) for(int i=0;i<n;i++) {
            float a=2*M_PI*i/n;
            unitCircle[n][i]=(simd_float2){cosf(a),sinf(a)};
        }
        int sizes[]={6,8,14};
        for(int s=0;s<3;s++){
            int rows=sizes[s];
            for(int j=0;j<=rows;j++){
                float a=M_PI*(j/(float)rows-.5f);
                latTable[rows][j]=(simd_float2){cosf(a),sinf(a)};
            }
        }
    });
}
static void sweep(Scene *s,Ring *rings,int count,V axis,int slices) {
    initTables();
    V prev[24],curr[24];
    for(int j=0;j<count;j++){
        Ring q=rings[j];
        V tangent=simd_normalize(rings[MIN(count-1,j+1)].p-rings[MAX(0,j-1)].p);
        V side=simd_normalize(simd_cross(tangent,axis)),up=simd_cross(side,tangent);
        for(int i=0;i<slices;i++){
            simd_float2 unit=unitCircle[slices][i];
            V surface=side*unit.x*q.w+up*unit.y*q.h;
#ifdef TIGER_EXPORT
            curr[i]=q.p+surface;
#else
            curr[i]=project(s,q.p+surface);
#endif
        }
        if (j) for(int i=0;i<slices;i++) {
            int k=(i+1)%slices;
            V a=prev[i],b=prev[k],c=curr[i],d=curr[k];
            V normal=simd_cross(d-a,c-b);
            float len=simd_length(normal);
            if (len<1e-7) continue;
            float lit=simd_dot(normal,P(-.36f,-.75f,.54f))*(normal.z<0?-1:1)/len;
            float factor=lit<-.24f?.74f:lit<.12f?.85f:lit<.48f?.94f:1;
            uint32_t fill=shade(q.color,factor);
            face(s,a,b,c,fill);face(s,b,d,c,fill);
        }
        memcpy(prev,curr,sizeof(V)*slices);
    }
}
static void ball(Scene *s,V p,float x,float y,float z,int color){
    initTables();
    int rows=x>.65?14:x>.2?8:6;
    int slices=rows==14?24:rows==8?14:10;
    V prev[24],curr[24];
    for(int j=0;j<=rows;j++){
        simd_float2 lat=latTable[rows][j];
        float cy=p.y+y*lat.y, rx=x*lat.x, rz=z*lat.x;
        for(int i=0;i<slices;i++){
            simd_float2 unit=unitCircle[slices][i];
            V v=P(p.x+rx*unit.x,cy,p.z+rz*unit.y);
#ifdef TIGER_EXPORT
            curr[i]=v;
#else
            curr[i]=project(s,v);
#endif
        }
        if (j) for(int i=0;i<slices;i++) {
            int k=(i+1)%slices;
            V a=prev[i],b=prev[k],c=curr[i],d=curr[k];
            V normal=simd_cross(d-a,c-b);
#ifndef TIGER_EXPORT
            if (normal.z<=0) continue;
#endif
            float len=simd_length(normal);
            if (len<1e-7) continue;
            float lit=simd_dot(normal,P(-.36f,-.75f,.54f))*(normal.z<0?-1:1)/len;
            float factor=lit<-.24f?.74f:lit<.12f?.85f:lit<.48f?.94f:1;
            uint32_t fill=shade(color,factor);
            face(s,a,b,c,fill);face(s,b,d,c,fill);
        }
        memcpy(prev,curr,sizeof(V)*slices);
    }
}
static void linkPart(Scene *s,V a,V b,float r,int col){
    V axis=fabsf(b.z-a.z)>.85*simd_distance(a,b)?P(1,0,0):P(0,0,1);
    Ring pair[]={{a,r,r,col},{b,r,r,col}};
    sweep(s,pair,2,axis,10);
}
// Conform the eye layers to the cheek so they stay flush at oblique angles.
static V cheekPoint(float x,float y,float h,float offset) {
    float u=x/.925f,v=(y+.165f)/.802f;
    return P(x,h+y,.275f+.735f*sqrtf(fmaxf(0.f,1-u*u-v*v))+offset);
}
static void oval(Scene *s,float h,float x,float y,float w,float r,float offset,int color) {
    initTables();
#ifndef TIGER_EXPORT
    if (s->cs<-.35f) return;
#endif
    uint32_t fill=shade(color,1);
    V prev[20],curr[20];
    for(int j=0;j<=3;j++){
        float s3=j/3.f;
        for(int i=0;i<20;i++){
            simd_float2 unit=unitCircle[20][i];
            V p=cheekPoint(x+w*s3*unit.x,y+r*s3*unit.y,h,offset);
#ifdef TIGER_EXPORT
            curr[i]=p;
#else
            curr[i]=project(s,p);
#endif
        }
        if(j) for(int i=0;i<20;i++){
            int k=(i+1)%20;
            face(s,prev[i],curr[i],curr[k],fill);
            if(j>1) face(s,prev[i],curr[k],prev[k],fill);
        }
        memcpy(prev,curr,sizeof(prev));
    }
}
// Three damped joints in the moving body's frame. Apply velocity changes
// as impulses, then integrate at most 1/120 s per substep.
void TigerTailStep(TigerTail *tail, double dt, double turn, CGPoint travel, double yaw) {
    if (dt<=0) return;
    simd_float2 velocity={travel.x/dt,travel.y/dt};
    simd_float2 dv=velocity-tail->velocity;
    tail->velocity=velocity;
    simd_float2 kick={-simd_dot(dv,((simd_float2){cos(yaw),-sin(yaw)})),
                      simd_dot(dv,((simd_float2){sin(yaw),cos(yaw)}))*.38f};
    kick=simd_clamp(kick,((simd_float2){-7,-3}),((simd_float2){7,3}));
    for(int j=0;j<3;j++){
        tail->angle[j].x+=turn;
        tail->speed[j]+=kick;
    }
    int steps=ceil(dt*120);
    float h=dt/steps;
    for(int k=0;k<steps;k++) for(int j=0;j<3;j++){
        float w=22-4*j;
        simd_float2 parent=j ? tail->angle[j-1] : (simd_float2){0,0};
        tail->speed[j]+=h*(w*w*(parent-tail->angle[j])-1.32f*w*tail->speed[j]);
        tail->angle[j]+=h*tail->speed[j];
        simd_float2 limit={1.12f,.26f};
        tail->angle[j]=simd_clamp(tail->angle[j],-limit,limit);
    }
    tail->active=NO;
    for(int j=0;j<3;j++)
        if(simd_length_squared(tail->angle[j])>.000064f || simd_length_squared(tail->speed[j])>.0144f)
            tail->active=YES;
    if(!tail->active) for(int j=0;j<3;j++) tail->angle[j]=tail->speed[j]=(simd_float2){0,0};
}
// Integrate fixed-length segments. The wave reaches the tip after the root.
static void tigerTail(Scene *s,float phase,float run,int act,const TigerTail *motion) {
    static const float radius[]={.11,.13,.145,.155,.17,.175,.18,.19,.20,.21,.22,.21,.17,.19,.29,.33,.30,.155,.003};
    float wag=act==21 ? sinf(phase) : 0;
    float perk=(act==14 || act==18) ? sinf(phase) : 0;
    Ring tail[19];
    V p=P(0,.94,-.23);
    for(int i=0;i<=18;i++){
        float t=i/18.f;
        if(i){
            int joint=(i-1)/6;
            simd_float2 bend={0,0};
            if(motion){
                simd_float2 prev=joint ? motion->angle[joint-1] : bend;
                bend=prev+(motion->angle[joint]-prev)*((i-6*joint)/6.f);
            }
            // Bend up in elevation, sweep left and right in azimuth.
            // A delayed tip keeps the arc through the middle of each swing.
            float idle=motion ? motion->sway.x*cosf(1.35f*t)-motion->sway.y*sinf(1.35f*t) : 0;
            float wave=wag*sinf(4*phase-1.6f*t)+.38f*run*sinf(phase-2.1f*t);
            float arch=t*t*(3-2*t);
            float angle=fminf(1.43f,-.50f+1.92f*arch+.07f*perk+.48f*bend.y);
            float yaw=idle+1.27f*wave+bend.x;
            yaw=fminf(1.67f,fmaxf(-1.67f,yaw));
            p+=.135f*P(cosf(angle)*sinf(yaw),sinf(angle),-cosf(angle)*cosf(yaw));
        }
        int color=i>=17 ? cream : i==4 || i==7 || i==10 ? brown : i==13 ? navy : gold;
        tail[i]=(Ring){p,radius[i],radius[i],color};
    }
    sweep(s,tail,19,P(0,1,0),14);
    V up=simd_normalize(tail[18].p-tail[16].p);
    V side=simd_normalize(simd_cross(up,P(0,1,0)));
    for(int f=-1;f<=1;f+=2){
        V tuft=tail[16].p+side*(.19f*f);
        Ring fur[]={{tuft-.19f*up,.115,.16,gold},{tuft,.158,.19,gold},
            {tuft+.18f*up+.063f*f*side,.107,.12,cream},
            {tuft+(f>0?.28f:.21f)*up+.16f*f*side,.002,.002,cream}};
        sweep(s,fur,4,P(0,1,0),9);
    }
    up=simd_normalize(tail[14].p-tail[11].p);
    side=simd_normalize(simd_cross(up,P(0,1,0)));
    V normal=simd_cross(side,up);
    V bow=tail[12].p+.205f*normal;
    for(int f=-1;f<=1;f+=2){
        V axis=f*side+.34f*up;
        Ring loop[]={{bow,.038,.04,navy},{bow+.23f*axis,.17,.09,navy},
            {bow+.30f*axis,.158,.083,0x706996},{bow+.35f*axis,.003,.004,navy}};
        sweep(s,loop,4,P(0,1,0),10);
        V end=bow-.38f*up+(.21f*f+.08f*wag*sinf(5*phase-2.5f))*side;
        Ring ribbon[]={{bow,.045,.03,navy},{bow-.22f*up+.11f*f*side,.074,.03,navy},
            {end,.084,.022,0x524D79},{end-.09f*up+.055f*f*side,.003,.003,light}};
        sweep(s,ribbon,4,P(0,1,0),8);
    }
    ball(s,bow+.06f*normal,.104,.104,.096,navy);
    ball(s,bow+.145f*normal,.055,.055,.027,light);
}
static void model(Scene *s,float phase,float run,int act,float headYaw,const TigerTail *motion,BOOL bodyOnly) {
    float swing=run*sinf(phase),lift=run*fabsf(cosf(phase));
    float reach=act ? sinf(phase) : 0;
    float groom=act==23 ? fminf(1,reach*1.65f) : 0;
    float lick=groom*MAX(0,-cosf(6*phase));
    float jump=act==14 ? .32*reach : 0;
    s->bob=lift*.074+jump;
    ball(s,P(0,1.37,0),.49,.54,.34,gold);
    ball(s,P(0,1.37,.17),.32,.47,.22,dark);
    ball(s,P(0,.96,0),.49,.26,.34,dark);
    ball(s,P(0,1.11,0),.49,.10,.36,ink);
    ball(s,P(0,1.12,.36),.11,.065,.04,light);
    ball(s,P(0,1.38,.395),.115,.145,.04,0xBE742A);
    ball(s,P(0,1.39,.424),.086,.108,.023,light);
    linkPart(s,P(-.048,1.39,.45),P(.048,1.39,.45),.018,brown);
    for (int sign=-1;sign<=1;sign+=2){
        float f=sign, step=f*swing, rise=run*MAX(0,f*cosf(phase));
        linkPart(s,P(.29*f,1.75,.26),P(.055*f,1.48,.416),.028,gold);
        V hip=P(f*.235,.92,0), knee=P(f*.24,.61+.17*rise,.32*step+.09*rise);
        V foot=P(f*.24,.245+.26*rise-s->bob+jump,.56*step);
        linkPart(s,hip,knee,.17,skin);linkPart(s,hip,.45f*hip+.55f*knee,.205,dark);
        if(sign==1) {
            linkPart(s,.33f*hip+.67f*knee,.18f*hip+.82f*knee,.18,ink);
            ball(s,.25f*hip+.75f*knee+P(.07,0,.16),.055,.05,.032,light);
        }
        ball(s,knee,.165,.16,.16,skin); linkPart(s,knee,foot,.14,cream);
        ball(s,foot+P(0,0,.066),.20,.195,.275,navy);
        ball(s,foot+P(0,-.115,.07),.202,.09,.276,cream);
        for(int t=-1;t<=1;t+=2) linkPart(s,foot+P(-.086,.083+t*.05,.263),foot+P(.086,.083-t*.05,.263),.021,gold);
        V shoulder=P(.42*f,1.60,0), elbow=P(.60*f,1.29,-.23*step);
        V paw=P(.67*f,1.05+.28*fabsf(step),.15-.58*step);
        if(act==12) paw=P(.46*f,1.40+.10*f*reach,.89+.12*reach);
        if(act==13 && sign==-1) paw+=P(.2,.42,1.12)*reach;
        if(act==16 && sign==1) {
            elbow+=P(.35,.28,.28)*reach;
            paw+=P(.61+.20*sinf(phase*5),.96,.45)*reach;
        }
        if(act==18) {
            elbow+=P(.36*f,.47,.21)*reach;
            paw+=P(.64*f,1.33,.24)*reach;
        }
        if(act==19 || act==20) {
            float a=(act==19 ? 1 : -1)*phase*2;
            paw+=P(.26*f,.5+.37*f*sinf(a),.44+.32*f*cosf(a))*reach;
        }
        if(act==14) {elbow+=P(.27*f,.35,.38)*reach;paw+=P(.45*f,.97,.5)*reach;}
        if(act==23 && sign==-1) {
            elbow+=P(.17,.12,.52)*groom;
            paw+=P(.49,.50+.044*lick,.89)*groom;
        }
        if(act==15) paw=P(.29*f,1.32,.65);
        linkPart(s,shoulder,elbow,.155,gold);linkPart(s,elbow,paw,.126,dark);
        ball(s,elbow,.14,.14,.14,dark);ball(s,paw,.241,.235,.205,gold);
        ball(s,paw+P(0,0,.04),.221,.21,.181,ink);
        ball(s,paw+P(0,-.035,.219),.105,.086,.037,gold);
        for(int j=-1;j<2;j++) ball(s,paw+P(j*.11,.127-.056*abs(j),.19),.052,.053,.045,light);
    }
    if (!bodyOnly) tigerTail(s,phase,run,act,motion);
    // Switch to the neck transform only after drawing the body and tail.
    s->cs=cosf(headYaw); s->sn=sinf(headYaw);
    if(act==22) {
        float angle=.31f*reach*(.8f+.2f*sinf(3*phase));
        s->tiltSin=sinf(angle); s->tiltCos=cosf(angle);
    }
    float h=2.55-.105*groom-.055*lick+.035*lift-(act==15?.23:0)+(act==18?.10:act==13?-.12:0)*reach;
    ball(s,P(0,h,-.12),1.095,1.04,.95,gold);
    ball(s,P(0,h-.165,.275),.925,.802,.735,skin);
    if(lick>.02) ball(s,P(-.056,h-.46-.059*lick,1.03),.075,.098*lick,.052,0xEB7783);
    for(int f=-1;f<=1;f+=2) {
        // Rotate the ear layers together about their attachment, in head space.
        float twitch=act==(f<0 ? 24 : 25) ? reach*(.39f+.33f*sinf(5*phase)) : 0;
        float a=.33f+twitch;
        V base=P(.70*f,h+.47,-.12), axis=P(f*sinf(a),cosf(a),0);
        V ear=base+.345f*axis;
        ball(s,ear,.354,.358,.224,ink);
        ball(s,ear+P(0,0,.115),.278,.272,.152,0xD88275);
        ball(s,ear+P(0,0,.143),.236,.23,.143,pink);
        V tuft=ear-.11f*axis+P(0,0,.234);
        ball(s,tuft,.20,.117,.076,cream);
        for(int k=-1;k<=1;k++){
            V tip=tuft+(.16f-.035f*abs(k))*axis+P(k*.144,0,.035);
            Ring fluff[]={{tuft,.083,.054,cream},{tip,.002,.002,cream}};
            sweep(s,fluff,2,P(0,0,1),7);
        }
        // Layered side and rear hair, tapered ivory tips.
        for(int j=0;j<4;j++){
            float a=j*.48, xx=f*cosf(a),zz=-sinf(a);
            V p=P(xx,h,zz);
            Ring lock[]={{P(xx*.66,h+.64,zz*.68),.02,.02,gold},
                {p+P(-xx*.095,.16,.03),.32,.32,gold},{p+P(-xx*.08,-.12,0),.34,.35,gold},
                {p+P(-xx*.075,-.216,0),.32,.35,brown},{p+P(-xx*.10,-.52,-.05),.30,.33,gold},
                {p+P(-xx*.085,-.78,-.10),.265,.28,gold},
                {p+P(xx*.07,-.93,-.13-.14*swing*f),.16,.17,cream},
                {p+P(xx*.29,-.96-.15*swing*f,-.22-.14*lift),.003,.003,cream}};
            sweep(s,lock,8,P(0,0,1),10);
        }
        Ring cheek[]={ {P(.57*f,h+.72,.30),.02,.02,gold},{P(.77*f,h+.36,.50),.237,.26,gold},
            {P(.84*f,h+.07,.54),.226,.25,gold},{P(.84*f,h-.02,.56),.22,.24,brown},
            {P(.835*f,h-.32,.53),.196,.24,gold},{P(.80*f,h-.53,.54),.164,.20,gold},
            {P(.71*f,h-.70,.64),.11,.11,cream},{P(.57*f,h-.75,.73),.002,.002,cream}};
        sweep(s,cheek,8,P(0,0,1),12);
        float ex=.354*f;
        if(act==15 || act==14 || act==17 || lick>.5 || (act==18 && reach>.45)) {
            for(int j=0;j<6;j++) {
                float a=j/6.f,b=(j+1)/6.f;
                linkPart(s,cheekPoint(ex-.145+.29*a,-.19+.055*sin(a*M_PI),h,.018),
                    cheekPoint(ex-.145+.29*b,-.19+.055*sin(b*M_PI),h,.018),.028,ink);
            }
        } else {
            oval(s,h,ex,-.19,.198,.256,.019,ink);
            oval(s,h,ex,-.221,.174,.222,.028,0x548235);
            oval(s,h,ex,-.155,.107,.156,.036,0x183618);
            oval(s,h,ex,-.349,.118,.077,.04,0xB5DF45);
            oval(s,h,ex-.061,-.098,.055,.064,.044,0xFFFFFF);
            oval(s,h,ex+.074,-.268,.026,.026,.044,cream);
            linkPart(s,cheekPoint(ex+.122*f,-.049,h,.02),cheekPoint(ex+.236*f,.021,h,.015),.026,ink);
        }
        oval(s,h,.51*f,-.469,.107,.051,.016,pink);
        for(int j=0;j<5;j++){
            float a=j*M_PI/5,b=(j+1)*M_PI/5;
            linkPart(s,P(f*(.06-.06*cos(a)),h-.42-.036*sin(a),.956),P(f*(.06-.06*cos(b)),h-.42-.036*sin(b),.956),.015,ink);
        }
    }
    for(int i=-2;i<=2;i++){
        float x=i*.26, z=.958-.52*x*x;
        int strand=i%2 ? 0xF6B746 : gold;
        Ring bang[]={{P(.16*x,h+1.046,-.03),.04,.05,gold},{P(.6*x,h+.90,.44),.185,.20,gold},
            {P(.91*x,h+.63,z-.22),.209,.20,gold},{P(x,h+.46,z-.075),.19,.15,strand},
            {P(x,h+.31,z-.016),.174,.117,light},{P(x+.035,h+.14+.02*(i%2),z+.031),.149,.081,strand},
            {P(x+.078,h+.046+.045*(i%2),z+.03),.001,.001,strand}};
        sweep(s,bang,7,P(0,0,1),12);
    }
    Ring curl[]={{P(0,h+.94,-.04),.035,.04,brown},{P(.18,h+1.18,-.04),.075,.072,gold},
        {P(.126,h+1.37,-.04),.087,.09,gold},{P(-.054,h+1.46,-.04),.075,.073,light},
        {P(-.23,h+1.42,-.04),.05,.055,light},{P(-.34,h+1.28,-.04),.002,.002,gold}};
    sweep(s,curl,6,P(0,0,1),10);
}
static NSMutableData *tigerBaseCache;
static float *tigerScratchDepth;
static size_t tigerScratchCount;
static double tigerBaseBodyAngle, tigerBaseHeadAngle;
static int tigerBaseMinX, tigerBaseMaxX, tigerBaseMinY, tigerBaseMaxY;

void TigerMeshReleaseCache(void) {
    if (!NSThread.isMainThread) return;
    tigerBaseCache=nil;
    free(tigerScratchDepth);
    tigerScratchDepth=NULL;
    tigerScratchCount=0;
}

NSImage *TigerRender(double yaw,double phase,double run,int act,int n){
    return TigerRenderLook(yaw,yaw,0,phase,run,act,n);
}
NSImage *TigerRenderLook(double yaw,double headYaw,const TigerTail *motion,double phase,double run,int act,int n){
    NSBitmapImageRep *rep=[[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:n pixelsHigh:n
        bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:n*4 bitsPerPixel:32];
    if (!rep) return nil;
    size_t count=(size_t)n*n;
    size_t bytes=count*sizeof(float);
    BOOL onMain=NSThread.isMainThread;
    float *depth=NULL;
    if (onMain) {
        if (tigerScratchCount<count) {
            float *grown=realloc(tigerScratchDepth,bytes);
            if (!grown) return nil;
            tigerScratchDepth=grown;
            tigerScratchCount=count;
        }
        depth=tigerScratchDepth;
    } else {
        depth=malloc(bytes);
        if (!depth) return nil;
    }
    Scene s={depth,(uint32_t *)rep.bitmapData,n,n,-1,n,-1,cos(yaw),sin(yaw),0,0,0};
    // A single unoutlined pose and its Z buffer suffice for all tail-only
    // frames (both idle sway and spring settle). Keep the tail depth-tested
    // even when it swings behind the body.
    BOOL reuse=motion && !run && (!act || act==21) && (n==144 || n==288) && onMain;
    if (reuse && tigerBaseCache.length==2*bytes && tigerBaseBodyAngle==yaw && tigerBaseHeadAngle==headYaw) {
        memcpy(s.depth,tigerBaseCache.bytes,bytes);
        memcpy(s.pixel,(const char *)tigerBaseCache.bytes+bytes,bytes);
        s.minX=tigerBaseMinX; s.maxX=tigerBaseMaxX;
        s.minY=tigerBaseMinY; s.maxY=tigerBaseMaxY;
    } else {
        const simd_float4 far=-100.f;
        size_t vec=count&~(size_t)3;
        for(size_t i=0;i<vec;i+=4) *(simd_float4 *)(s.depth+i)=far;
        for(size_t i=vec;i<count;i++) s.depth[i]=-100.f;
        memset(s.pixel,0,bytes);
        Scene body=s;
        model(&body,phase,run,act,headYaw,motion,reuse);
        s.minX=body.minX; s.maxX=body.maxX;
        s.minY=body.minY; s.maxY=body.maxY;
        if (reuse) {
            if (tigerBaseCache.length!=2*bytes) tigerBaseCache=[NSMutableData dataWithLength:2*bytes];
            memcpy(tigerBaseCache.mutableBytes,s.depth,bytes);
            memcpy((char *)tigerBaseCache.mutableBytes+bytes,s.pixel,bytes);
            tigerBaseBodyAngle=yaw; tigerBaseHeadAngle=headYaw;
            tigerBaseMinX=s.minX; tigerBaseMaxX=s.maxX;
            tigerBaseMinY=s.minY; tigerBaseMaxY=s.maxY;
        }
    }
    if (reuse) tigerTail(&s,phase,run,act,motion);
    int edge=MAX(1,n/122);
    if (s.minX<=s.maxX && s.minY<=s.maxY) {
        int y0=MAX(edge,s.minY-edge), y1=MIN(n-1-edge,s.maxY+edge);
        int x0=MAX(edge,s.minX-edge), x1=MIN(n-1-edge,s.maxX+edge);
        int rowOff=edge*n;
        uint32_t outline=shade(ink,.96f);
        for(int y=y0;y<=y1;y++){
            const float *dr=s.depth+y*n;
            uint32_t *pr=s.pixel+y*n;
            for(int x=x0;x<=x1;x++){
                float z=dr[x];
                float near=fmaxf(fmaxf(dr[x-edge],dr[x+edge]),fmaxf(dr[x-rowOff],dr[x+rowOff]));
                if(near-z>.29f) pr[x]=outline;
            }
        }
    }
    if (!onMain) free(depth);
    NSImage *image=[[NSImage alloc] initWithSize:NSMakeSize(n,n)];
    [image addRepresentation:rep];
    return image;
}
