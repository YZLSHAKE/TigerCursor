#import "TigerMesh.h"
#import <simd/simd.h>
// Small orthographic Z-buffer. Camera looks down onto +Y-up model, +Z forward.
typedef simd_float3 V;
#define P(x,y,z) ((V){x,y,z})
typedef struct { float *depth; uint32_t *pixel; int n,minX,maxX,minY,maxY; float cs,sn,bob,tiltSin,tiltCos,pitchSin,pitchCos; V offset; BOOL animal; } Scene;
enum { gold=0xFFC656, light=0xFFE093, cream=0xFFF1DA, brown=0x914826, ink=0x382328,
       navy=0x423965, dark=0x383444, skin=0xFFE4D3, pink=0xFFAC9A, gray=0x746676 };
static double gOutlineWidth = 0.35;
void TigerSetOutlineWidth(double width) {
    gOutlineWidth = width < 0.0 ? 0.0 : (width > 1.0 ? 1.0 : width);
}
double TigerOutlineWidth(void) {
    return gOutlineWidth;
}
static double gShadowStrength = 0.65;
void TigerSetShadowStrength(double strength) {
    gShadowStrength = strength < 0.0 ? 0.0 : (strength > 1.0 ? 1.0 : strength);
}
double TigerShadowStrength(void) {
    return gShadowStrength;
}

static V project(Scene *s,V v) {
    if(s->animal && s->pitchCos) {
        float y=v.y*s->pitchCos+v.z*s->pitchSin;
        v=P(v.x*s->tiltCos-y*s->tiltSin,y*s->tiltCos+v.x*s->tiltSin,v.z*s->pitchCos-v.y*s->pitchSin);
    } else if (s->tiltSin) {
        float y=v.y-1.86f;
        v=P(v.x*s->tiltCos-y*s->tiltSin,1.86f+v.x*s->tiltSin+y*s->tiltCos,v.z);
    }
    float x=v.x*s->cs+v.z*s->sn, z=v.z*s->cs-v.x*s->sn, y=v.y-1.88+s->bob+0.14f*(float)gShadowStrength;
    if(s->animal) {x+=s->offset.x; y+=s->offset.y; z+=s->offset.z;}
    // Reserve clean border margin as outline/shadow grows so 100% max values never clip canvas edges
    float sc=0.214f*(1.f-0.095f*(float)gOutlineWidth-0.03f*(float)gShadowStrength);
    return P(s->n*(.5f+x*sc),s->n*(.5f-(.891f*y-.454f*z)*sc),.454f*y+.891f*z);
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
            V u=d-a,v=c-b;
            if(s->animal) { u.z*=s->n*.214f; v.z*=s->n*.214f; }
            V normal=simd_cross(u,v);
            float len=simd_length(normal);
            if (len<1e-7) continue;
            float lit=simd_dot(normal,P(-.36f,-.75f,.54f))*(normal.z<0?-1:1)/len;
            float factor=lit<-.24f?.74f:lit<.12f?.85f:lit<.48f?.94f:1;
            uint32_t fill=shade(q.color,s->animal ? .78f+.22f*lit : factor);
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
            V u=d-a,v=c-b;
            if(s->animal) { u.z*=s->n*.214f; v.z*=s->n*.214f; }
            V normal=simd_cross(u,v);
#ifndef TIGER_EXPORT
            if (normal.z<=0) continue;
#endif
            float len=simd_length(normal);
            if (len<1e-7) continue;
            float lit=simd_dot(normal,P(-.36f,-.75f,.54f))/len;
            float factor=lit<-.24f?.74f:lit<.12f?.85f:lit<.48f?.94f:1;
            uint32_t fill=shade(color,s->animal ? .78f+.22f*lit : factor);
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
// Lift and lower with zero endpoint velocity. Sweep only while the paw is raised.
static V wave(float phase) {
    float t=phase/M_PI, k=fminf(1,fminf(t,1-t)*4);
    float up=k*k*(3-2*k), swing=sinf(phase*6)*up;
    return P(.56f*up+.24f*swing,up*(1.02f-.06f*swing*swing),.5f*up);
}

// Quadrupeds use local head coordinates so a curious glance pivots at the neck.
// species: 0=cat, 1=dog, 2=fox, 3=bunny, 4=redpanda
static void petHead(Scene *s,int species,BOOL midnight,BOOL ginger,BOOL caramel,int fur,float h,float z,
                    float yaw,float pitch,float tilt,float blink,float pant,float twitch,int ear,float lick,float hop) {
    BOOL dog=species==1, fox=species==2, bunny=species==3, panda=species==4;
    s->offset=P(s->sn*z,h,s->cs*z);
    s->cs=cosf(yaw); s->sn=sinf(yaw);
    s->tiltSin=sinf(tilt); s->tiltCos=cosf(tilt);
    s->pitchSin=sinf(pitch); s->pitchCos=cosf(pitch);
    int white=midnight?0x453e50:0xfff5e4, black=0x231b28;
    float width=dog?1.08f:panda?1.09f:fox?1.04f:bunny?.98f:1.00f;
    ball(s,P(0,0,0),width,bunny?.90f:.87f,fox?.92f:.88f,fur);
    if(ginger) {
        for(int i=-1;i<=1;i++) {
            float sx=i*.24f;
            linkPart(s,P(sx,.44,.69),P(sx*.75f,.76,.40),.042f,0xb85e22);
        }
    }
    if(panda) {
        // Dark raccoon-like tear streaks under eyes and white muzzle mask.
        for(int f=-1;f<=1;f+=2) {
            ball(s,P(.44*f,.33,.73),.155,.11,.065,white);
            ball(s,P(.62*f,-.20,.44),.42,.33,.28,white);
            linkPart(s,P(.38*f,-.02,.81),P(.30*f,-.32,.86),.075,0x3a2320);
        }
    }
    for (int f=-1;f<=1;f+=2) {
        float turn=f==ear?twitch:0;
        if(bunny) {
            // Long floppy lop-ears that sway with hops and ear twitches.
            float flare=.18f+turn*.85f+.28f*hop;
            V root=P(.72*f,.36,-.04);
            V mid=root+P(f*(.34f+.25f*flare),-.42f+.32f*flare,.08f);
            V tip=mid+P(f*(.18f+.22f*flare),-.62f+.35f*flare,.18f);
            Ring earL[]={{root,.22,.16,fur},{mid,.29,.18,fur},{tip,.23,.13,fur},{tip+P(.04*f,-.14,.04),.03,.03,fur}};
            sweep(s,earL,4,P(0,0,1),14);
            Ring innerL[]={{root+P(.04*f,-.06,.12),.11,.05,0xf7a4b4},
                           {mid+P(-.02*f,-.02,.13),.16,.05,0xf7a4b4},
                           {tip+P(-.02*f,.05,.10),.11,.04,0xf7a4b4}};
            sweep(s,innerL,3,P(0,0,1),10);
        } else if(panda) {
            // Rounded bear ears rimmed with crisp white fur.
            float liftE=.69f+turn*.18f;
            V ePos=P(.74*f,liftE,-.04);
            ball(s,ePos,.34,.35,.19,white);
            ball(s,ePos+P(-.03*f,-.03,.06),.25,.25,.14,0x3a2320);
            ball(s,ePos+P(-.04*f,-.04,.12),.17,.16,.09,0xf4d8c8);
        } else {
            float height=(fox?1.52f:dog?1.11f:1.30f)-turn*.55f;
            V top=P(f*((fox?.93f:dog?.79f:.87f)+turn),height,-.035);
            int tipCol=fox?0x2a2029:fur;
            Ring outer[]={{P(f*.62,.31,.02),fox?.45:.42,.31,fur},{P(f*.70,.68,0),fox?.36:.324,.255,fur},
                {top+P(-.035*f,-.14,0),.16,.12,tipCol},{top,.055,.045,tipCol},{top+P(0,.025,0),0,0,tipCol}};
            sweep(s,outer,5,P(0,0,1),18);
            int lining=fox?0xfff1dc:dog?0xa44a30:0xe58b94;
            Ring inner[]={{P(.69*f,.52,.287),.21,.06,lining},{P(.72*f,.68,.249),.19,.044,lining},
                {top+P(-.04*f,-.14,.117),.036,.025,fox?0xfff5e4:0xffb592}};
            sweep(s,inner,3,P(0,0,1),14);
        }
        if(dog || fox) {
            ball(s,P(.595*f,-.255,.388),fox?.48:.455,.388,.34,white);
            if(dog) ball(s,P(.46*f,.347,.708),.139,.075,.061,white);
            if(fox) {
                for(int j=0;j<2;j++) {
                    Ring tuft[]={{P(.82*f,-.20-j*.12,.30),.17,.17,white},
                                 {P((1.18-j*.06)*f,-.11-j*.18,.24),.014,.012,white}};
                    sweep(s,tuft,2,P(0,0,1),10);
                }
            }
        } else if(bunny) {
            ball(s,P(.56*f,-.22,.44),.38,.31,.30,caramel?0xfff5e6:white);
        } else if(!panda) {
            ball(s,P(.685*f,-.20,.295),.344,.316,.328,fur);
            for(int j=0;j<2;j++) {
                Ring tuft[]={{P(.77*f,-.18-j*.12,.30),.165,.18,fur},
                             {P((1.09-j*.065)*f,-.097-j*.19,.26),.012,.01,fur}};
                sweep(s,tuft,2,P(0,0,1),10);
            }
        }
        float x=(dog?.462f:panda?.445f:fox?.435f:bunny?.40f:.419f)*f;
        float y=dog?.027f:bunny?.01f:panda?.03f:.04f;
        float eye=dog?.167f:panda?.185f:bunny?.205f:fox?.215f:midnight?.249f:.224f;
        float open=1-blink;
        int iris=dog?0x844222:panda?0x4e2a1e:fox?0xe09c34:bunny?(caramel?0x7e4630:0xc45468):midnight?0xffcf52:ginger?0x7eb856:0xd5a959;
        if(open>.10) {
            ball(s,P(x,y,.791),eye+.021,(eye+.027)*open,.114,black);
            ball(s,P(x,y-.012,.846),eye,eye*open,.091,iris);
            ball(s,P(x,y+.018,.893),eye*(midnight?.64:.72),eye*.89*open,.066,0x1a1620);
            ball(s,P(x-.058,y+.088*open,.951),.055,.058*open,.026,0xffffff);
            ball(s,P(x+.072,y-.071*open,.952),.024,.023*open,.014,white);
        } else {
            linkPart(s,P(x-.15,y-.035,.843),P(x,y+.022,.867),.027,black);
            linkPart(s,P(x,y+.022,.867),P(x+.15,y-.035,.843),.027,black);
        }
        ball(s,P(.64*f,-.18,.712),.118,.046,.029,bunny?0xffa8ba:dog||fox?0xf4a272:0xd67e88);
        if(species==0) for(int j=0;j<3;j++) {
            V a=P(.50*f,-.238-.063*j,.80),b=P((1.21-.05*j)*f,-.12-.156*j,.70);
            linkPart(s,a,b,.012,0xffe5c7);
        }
    }
    if(species==0 && !midnight && !ginger) {
        Ring blaze[]={{P(0,-.36,.756),.41,.126,white},{P(0,-.16,.84),.21,.087,white},
                      {P(0,.10,.846),.055,.049,white},{P(0,.32,.80),.015,.026,white}};
        sweep(s,blaze,4,P(0,0,1),16);
    }
    float snout=fox?1.19f:dog?1.14f:panda?1.08f:bunny?.98f:1.005f;
    if(dog) ball(s,P(0,-.32,.926),.393,.179,.174,black);
    if(fox) ball(s,P(0,-.24,.95),.27,.19,.24,white);
    if(panda) ball(s,P(0,-.25,.88),.36,.24,.23,white);
    if(pant>.01 || lick>.01) {
        float length=.065+.115*pant+.13*lick;
        ball(s,P(-.094*lick,-.365-length*.39,snout-.035),.115,length,.071,0xf87989);
        linkPart(s,P(0,-.38,snout+.036),P(0,-.396-length*.68,snout+.036),.011,0xcf4b64);
    }
    for(int f=-1;f<=1;f+=2) {
        ball(s,P(.16*f,-.254,snout-.208),dog?.318:fox?.25:.244,.187,.20,white);
        V prev=P(0,-.246,snout+.006);
        for(int i=1;i<=5;i++) {
            float u=i/5.f;
            V v=P(.195*u*f,-.246-.082*sinf(u*M_PI*.92),snout+.006);
            linkPart(s,prev,v,.014,midnight?0xe4acaa:0x522d31); prev=v;
        }
    }
    int noseCol=(dog || fox || panda) ? black : bunny ? 0xf58fa4 : 0xeb8082;
    ball(s,P(0,-.146,snout),dog?.153:panda?.13:fox?.115:.091,dog?.104:panda?.092:.062,.076,noseCol);
    ball(s,P(-.033,-.112,snout+.069),.031,.015,.014,(dog||fox||panda)?0xa198a2:0xffddc9);
}

static void animal(Scene *s,float phase,float run,int act,float yaw,const TigerTail *motion,int coat) {
    // coat: 1=TuxedoCat, 2=Shiba, 3=MidnightCat, 4=GingerCat, 5=RedFox, 6=WhiteBunny, 7=CaramelBunny, 8=RedPanda
    int species=coat==2?1:coat==5?2:(coat==6||coat==7)?3:coat==8?4:0;
    BOOL dog=species==1, fox=species==2, bunny=species==3, panda=species==4;
    BOOL midnight=coat==3, ginger=coat==4, caramel=coat==7;
    int fur=dog?0xe98a39:fox?0xe35d25:bunny?(caramel?0xd9a372:0xfff7ee):panda?0xc74e24:midnight?0x242135:ginger?0xee9644:0x373343;
    int white=midnight?0x322e43:panda?0x2e201f:0xfff5e4;
    int legFur=(fox || panda) ? 0x2b2024 : fur;
    int pawCol=(fox || panda) ? 0x261d21 : (bunny ? (caramel?0xfff5e6:0xfff7ee) : white);
    float q=act ? fmaxf(0,sinf(phase)) : 0, walk=run*sinf(phase);
    float bunnyBinky=(bunny && act==14) ? q : 0;
    float bunnyStand=(bunny && act==18) ? q : 0;
    float bunnyWash=(bunny && act==23) ? q : 0;
    float foxDive=(fox && act==14) ? q : 0;
    float pandaThreat=(panda && act==14) ? q : 0;
    float pandaBeg=(panda && act==18) ? q : 0;
    float pandaTailHug=(panda && act==23) ? q : 0;
    float hop=bunny ? (run*fmaxf(0,sinf(phase)) + 1.65f*bunnyBinky) : 0;
    float leap=act==26 ? q : 0;
    float load=act==26 ? sinf(fminf(1,q*2.65f)*M_PI) : 0;
    float gallop=fminf(1,fmaxf(0,(run-.69f)*4.6f));
    float sleep=act==15?q:0, stretch=act==18?q:0;
    float sniff=(dog||fox) && act==23?q:0, wash=(species==0) && act==23?q:0;
    float play=act==14?q:0, knead=(species==0) && act==19?q:0;
    float upright=pandaThreat ? pandaThreat : (bunnyStand ? bunnyStand*.88f : pandaBeg*.66f);
    float crouch=stretch*((panda||bunny)?0:1)+.67*sniff+((species==0)?.56*play:0);
    float jump=bunnyBinky ? .48f*bunnyBinky : foxDive ? .34f*foxDive : dog?.32*play:panda?.16*play:.38*play*fmaxf(0,-cosf(phase));
    float sit=(1-fminf(1,run*1.75f+2*leap))*(1-crouch)*(1-play)*(1-sleep)*(1-upright);
    float hip=1.14-.31*sit-.39*sleep+.14*stretch*((panda||bunny)?0:1)-.16*upright-.10*pandaTailHug;
    float chest=1.29+.09*sit-.52*crouch-.58*sleep-.115*knead+.62*pandaThreat+.54*bunnyStand+.40*pandaBeg;
    float bodyWidth=dog?.77f:panda?.76f:bunny?.75f:fox?.64f:.665f;
    s->bob=.035+jump-.22*load+(bunny?.28*fminf(1.f,hop):run*(dog?.16:.085)*fabsf(sinf(phase)))+.09*gallop*sinf(phase);
    chest+=.11*leap+.07*gallop*cosf(phase);
    hip+=.045*leap-.07*gallop*cosf(phase);
    ball(s,P(0,hip,-.60),bodyWidth,bunny?.78:.72,bunny?.78:.82,fur);
    ball(s,P(0,chest,-.031),bodyWidth*.94,.73,bunny?.76:.846,fur);
    ball(s,P(0,chest-.086,.39),bodyWidth*.72,.632,.466,white);

    // Species-specific tail: curled Shiba plume, lush fox brush, bunny pom-pom, ringed panda tail, or cat tail.
    float sway=motion ? motion->sway.x*.52+motion->angle[2].x*.44 : 0;
    float wag=(act==21?q*sinf(phase*(dog?9:bunny?11:fox?7:5)):0)+walk*.26+sway;
    if(bunny) {
        V puff=P(.22*wag,hip-.02+.08*fminf(1.f,hop),-1.34);
        ball(s,puff,.36,.35,.36,caramel?0xfff5e6:0xffffff);
    } else {
        Ring tail[21];
        for(int j=0;j<=20;j++){
            float u=j/20.f, bend=1.30*wag*u*u;
            V v;
            if(dog) {
                float a=u*5.97f;
                v=P(.66*u+.34*bend,hip+.25+.68*(1-cosf(a))-.41*u,-.94-.77*sinf(a)-.28*u);
            } else if(fox) {
                // Big fluffy S-curved fox brush with generous white tip (extra dramatic sweep on act==21).
                float foxWave=(act==21 ? 1.55f : 1.f);
                v=P(.42*sinf(2.6*u)+.62*foxWave*bend,hip+.14+.72*sinf(2.1*u)-.18*u+.28*foxDive*u,-.92-1.52*u);
            } else if(panda) {
                // Thick, long ringed tail — wraps visibly around her side right up to her front paws/cheek on act==23!
                V normal=P(.28*sinf(2.2*u)+.45*bend,hip+.08+.24*sinf(2.5*u),-.96-1.44*u);
                V wrap=P(1.06f*sinf(u*2.75f),hip+.18+.66*u,-.86f+2.05f*u);
                v=normal+(wrap-normal)*pandaTailHug;
            } else {
                float up=fminf(1,run+leap+(1-run)*(act==21?q:0));
                float a=u*(midnight?1.66:2.79);
                V rest=P(1.33*sinf(a),hip+.02-(hip-.35)*sinf(u*1.58)+.25*bend,-.71-(.47+.59*sinf(u*1.57))*cosf(a)+.42*u);
                if(midnight) rest=P(-1.68*sinf(a),hip+.08-.58*sinf(u*2.8)+.45*u*u,-.74+.68*u*u);
                V high=P(.43*sinf(4*u)+.43*bend,hip+1.94*sinf(1.68*u),-.83-.95*sinf(2.8*u));
                v=rest+(high-rest)*up;
                v.z+=.31*bend;
                v.y+=.21f*u*u*wag;
            }
            float r;
            if(fox) r=(.17f+.25f*sinf(u*M_PI*.92f))*(1-.08*u);
            else if(panda) r=.25f*(1-.12*u);
            else r=(dog?.28f:.149f)*(1-.18f*u);
            if(j>=18) r*=sqrtf(fmaxf(0.f,1-(j-18)*(j-18)/4.f));
            int tcol=fur;
            if(fox) tcol=j>=13?0xfff6e8:fur;
            else if(panda) tcol=(j%4<2)?0x462319:fur;
            else if(ginger) tcol=(j>=16)?0xfff4de:(j%4==0?0xb85e22:fur);
            else tcol=j>15?white:fur;
            tail[j]=(Ring){v,r,r,tcol};
        }
        sweep(s,tail,21,(dog||fox||panda)?P(1,0,0):P(0,1,0),14);
    }
    for(int f=-1;f<=1;f+=2) {
        for(int front=0;front<=1;front++) {
            // Diagonal trot for dog/fox/panda; synchronized hop for bunny; cat walk/bound.
            float a=bunny ? phase+(front?0:M_PI*.45f) :
                phase+(f<0?M_PI-2.37*gallop:0)+(front?0:(dog||fox||panda)?M_PI:2.32+.70*gallop);
            float stride=run*cosf(a), rise=run*fmaxf(0,-sinf(a));
            float x=f*(front?.386:.455),z=front?.39:-.70;
            V base=P(x,front?chest:hip,z);
            V paw=P(x+.11*f*(!front)*sit,.295+rise*(dog?.34:bunny?.38:.235),z+.17+stride*(dog?.46:fox?.48:.365));
            paw.z+=stride*(.15+.24*gallop)+(front?.86:-.81)*leap;
            paw.y+=rise*(.10+.13*gallop)+.65*leap+.22*load;
            if (!front) {
                paw.z+=.42*(sit+upright*.65f);
                ball(s,base+P(.048*f,-.14,.055),bunny?.38:.332,.47,.456,fur);
            } else {
                paw+=P(.08*f,.02,.66)*stretch*((panda||bunny)?0:1);
                // RedPanda iconic bipedal high-paw threat stance!
                if(pandaThreat>0.01f) paw+=P(.38f*f+.10f*sinf(phase*6.f),1.48f,.44f)*pandaThreat;
                // RedPanda standing apple-begging stance!
                if(pandaBeg>0.01f) paw+=P(-.06f*f,.86f+.20f*sinf(phase*7.f),.68f)*pandaBeg;
                // RedPanda cozy tail hug!
                if(pandaTailHug>0.01f) paw+=P(.22f+.14f*f,.48f,.62f)*pandaTailHug;
                // Bunny authentic periscope stand (paws tucked neatly at chest)!
                if(bunnyStand>0.01f) paw+=P(-.12f*f,.72f,.44f)*bunnyStand;
                // Bunny BOTH paws lift to groom floppy ear!
                if(bunnyWash>0.01f) paw+=P(f<0 ? .08f : -.28f,1.34f+.22f*sinf(5*phase),.76f)*bunnyWash;
                // RedFox steep snow-dive pounce!
                if(foxDive>0.01f) paw+=P(.05f*f,.18f-.26f*cosf(phase),.86f)*foxDive;
                paw+=P(0,.08,-.08)*sleep;
                paw+=P(0,.11*(1+f*sinf(phase*7)),.30+.13*f*cosf(phase*7))*knead;
                if(act==12) paw+=P(.10*f,.58+.09*f*cosf(phase*4),.36)*q;
                if(act==13 && f==-1) paw+=P(.055,dog?.42:.32,dog?.54:.78)*q;
                if(act==16 && f==1) paw+=(dog||fox) ? P(.14,.59,.68)*q : P(.29,.55+.18*sinf(phase*5),.46)*q;
                if(act==19 && (dog||fox||bunny||panda)) paw+=P(.08*f,.22*(1+f*sinf(phase*8)),.46+.24*f*cosf(phase*8))*q;
                if(act==20 && !dog) paw+=P(0,.42+.17*f*sinf(phase*6),.39)*q;
                if(f<0) paw+=P(.115,1.48+.25*sinf(5*phase),.83)*wash;
                paw+=P(.10*f,.26,dog?.42:.63)*play*((panda||fox||bunny)?0:1);
                if(bunnyBinky>0.01f) paw+=P(.14f*f,.34f,.46f)*bunnyBinky;
            }
            V knee=(base+paw)*.5f+P(0,.018+.15*rise, (front?-1:1)*(.115+.17*rise));
            float r=dog?.211:panda?.215:fox?.162:.169;
            linkPart(s,base,knee,r,panda?legFur:fur); ball(s,knee,r,r,r,legFur);
            linkPart(s,knee,paw,r*.89,legFur);
            ball(s,paw,.231,.188,bunny&&!front?.32:.254,pawCol);
            for(int i=-1;i<=1;i++) ball(s,paw+P(i*.107,-.041,.138-.029*abs(i)),.093,.116,.126,pawCol);
        }
    }
    float throat=chest+.30;
    int collar=dog?0x188c81:fox?0x2c8e68:bunny?(caramel?0x4db89c:0xf2798f):panda?0xd89d32:ginger?0x3e8cd0:midnight?0x7871cf:0xd34143;
    ball(s,P(0,throat,.225),.742,.174,.689,collar);
    if(dog || fox) {
        Ring tie[]={{P(0,throat-.51,.886),.026,.044,collar},{P(0,throat-.06,.82),.444,.115,collar}};
        sweep(s,tie,2,P(0,0,1),16);
    }
    ball(s,P(0,throat-.164,.945),.136,.139,.087,0xffbc35);
    ball(s,P(-.034,throat-.126,1.018),.044,.04,.021,cream);
    linkPart(s,P(-.054,throat-.189,1.026),P(.055,throat-.189,1.026),.014,brown);

    float tilt=act==22?q*(fox?.46f:dog?.39f:.24f):-.206*(wash+bunnyWash)+.24f*pandaTailHug;
    float pitch=.28-.32*crouch-.39*sniff-.24*(wash+bunnyWash)-.46*foxDive+.18*pandaThreat+.12*bunnyStand+.10*pandaBeg;
    float nod=sniff*(.064*cosf(phase*8)-.185)-.097*(wash+bunnyWash);
    float pant=dog ? .20*(1-sleep)+.24*run+(act==20 ? q*(.54+.22*sinf(phase*9)):0) : 0;
    if(act==20 && dog) pitch+=.10*q;
    float blink=act==17?fminf(1,1.45*q):fminf(1,sleep+wash+bunnyWash+pandaTailHug+.92*knead);
    yaw+=sniff*.21*sinf(phase*4)+bunnyStand*.42f*sinf(phase*3.f)+bunnyBinky*.34f*sinf(phase*3.f);
    float twitch=q*((bunny?.44f:.235f)+.18f*sinf(phase*5));
    petHead(s,species,midnight,ginger,caramel,fur,chest+1.035+nod,.35+.28*crouch-.16*upright,yaw,pitch,tilt,blink,pant,twitch,
            act==24?-1:act==25?1:(bunnyWash>.1f?-1:0),wash+bunnyWash*.6f,hop);
}

static void model(Scene *s,float phase,float run,int act,float headYaw,const TigerTail *motion,BOOL bodyOnly) {
    float swing=run*sinf(phase)*(1+.28*run),lift=run*fabsf(cosf(phase));
    float reach=act ? sinf(phase) : 0;
    float groom=act==23 ? fminf(1,reach*1.65f) : 0;
    float lick=groom*MAX(0,-cosf(6*phase));
    float jump=act==14 ? .32*reach : 0;
    // Sit down smoothly whenever squinting (act==15 打盹 or act==17 眯眼) — zero 1-frame snap!
    float sit=(act==15) ? fminf(1.f,reach*2.2f) : (act==17 ? fminf(1.f,reach*1.55f) : 0.f);
    float patTap=(act==13) ? reach*reach : 0.f;
    s->bob=lift*.074+jump-0.54f*sit-0.06f*patTap;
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
        V hip=P(f*.235,.92,0);
        V standKnee=P(f*.24,.61+.17*rise,.32*step+.09*rise);
        V standFoot=P(f*.24,.245+.26*rise-lift*.074f,.56*step);
        V sitKnee=P(f*.38,.86,.44);
        V sitFoot=P(f*.46,.78,.86);
        V knee=standKnee+(sitKnee-standKnee)*sit;
        V foot=standFoot+(sitFoot-standFoot)*sit;
        linkPart(s,hip,knee,.17,skin);linkPart(s,hip,.45f*hip+.55f*knee,.205,dark);
        if(sign==1) {
            linkPart(s,.33f*hip+.67f*knee,.18f*hip+.82f*knee,.18,ink);
            ball(s,.25f*hip+.75f*knee+P(.07,0,.16),.055,.05,.032,light);
        }
        ball(s,knee,.165,.16,.16,skin); linkPart(s,knee,foot,.14,cream);
        ball(s,foot+P(0,0,.066),.20,.195,.275,navy);
        ball(s,foot+P(0,-.115,.07),.202,.09,.276,cream);
        for(int t=-1;t<=1;t+=2) linkPart(s,foot+P(-.086,.083+t*.05,.263),foot+P(.086,.083-t*.05,.263),.021,gold);
        V shoulder=P(.42*f,1.60,0);
        V paw=P(.66*f,1.06+.26*fabsf(step),.15-.54*step);
        if(act==12) paw=P(.46*f,1.40+.10*f*reach,.89+.12*reach);
        if(act==13 && sign==-1) {
            // Silky-smooth C1 downward-forward pat with natural chibi stubby arm (no elbow joint)
            V tapPaw=P(-.46f,.96f,.42f);
            paw=paw+(tapPaw-paw)*patTap;
        }
        if(act==16 && sign==1) {
            paw+=wave(phase);
        }
        if(act==18) {
            paw+=P(.56*f,1.25,.24)*reach;
        }
        if(act==19 || act==20) {
            // Ju Fufu martial-arts tiger claw combo: crisp alternating forward kung-fu jabs!
            float jab=f*sinf((act==19 ? 1 : -1)*phase*5.f);
            float punch=fmaxf(0.f,jab);
            paw+=P(-.18f*f*punch,.44f+.22f*punch,.32f+.52f*punch)*reach;
        }
        if(act==14) { paw+=P(.44f*f,.98f,.48f)*reach; }
        if(act==23 && sign==-1) {
            paw+=P(.48,.50+.044*lick,.86)*groom;
        }
        if(sit>0.01f) {
            V lapPaw=P(.32*f,1.08,.60);
            paw=paw+(lapPaw-paw)*sit;
        }
        // Smooth jointless single-piece chibi arm sleeve directly from shoulder to paw
        V cuff=shoulder*0.42f+paw*0.58f;
        linkPart(s,shoulder,cuff,.152f,gold);
        linkPart(s,cuff,paw,.134f,dark);
        ball(s,paw,.241,.235,.205,gold);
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
    float h=2.55-.105*groom-.055*lick+.035*lift-.14f*sit+(act==18?.10:act==13?-.12:0)*reach;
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
        if((act==15 && sit>.35f) || act==14 || (act==17 && sit>.35f) || lick>.5 || (act==18 && reach>.45)) {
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
static void chinatsuModel(Scene *s,float phase,float run,int act,float headYaw,const TigerTail *motion) {
    // Zenless Zone Zero — Chinatsu / Sunna (千夏 · 妄想天使), matched directly to official standing artwork:
    // Creamy pale pistachio-green hair fading to sage-mint wavy locks & high side-ponytail w/ pointed aqua bow,
    // parted wispy bangs w/ bandage/X/triangle hairpins, prismatic aqua-gold-coral eyes,
    // white collared puff-sleeve shirt + bright RED necktie + pink backpack & straps + big white angel wings,
    // pink-and-white striped arm warmers, mint polka-dot waist bow w/ yellow Tamagotchi pet,
    // jagged black feather tutu skirt, pink garter straps + cat pouch + white stocking (right leg) / bare leg + black ring (left leg),
    // BOTH legs in fluffy pink-and-white striped leg warmers, pink-and-ice-white platform Mary Jane shoes!
    enum {
        cHairTop    = 0xE2ECD8, // creamy pale pistachio-white top & bangs
        cHairMid    = 0xB8D8C6, // soft pastel celadon mid-hair
        cHairEnd    = 0x7BAEA0, // dusty sage-mint wavy ends & lower ponytail
        cHairTip    = 0x9995B2, // subtle lavender-gray curly tip accent
        cAquaBow    = 0x67DEC2, // glossy pointed aqua-mint ribbon & waist bow
        cAquaDark   = 0x39A994, // bow shadow / knot
        cShirt      = 0xF5F8FD, // crisp cool-white idol blouse
        cRedTie     = 0xCC333B, // signature bright crimson necktie
        cPinkMain   = 0xF284AB, // backpack, straps, garter, arm/leg warmer stripes
        cPinkLight  = 0xFFE6F0, // light pink-white stripe band
        cPinkShoe   = 0xDF6A97, // bright berry-pink Mary Jane shoe upper
        cShoeSole   = 0xDCE6F0, // chunky pale ice-white platform sole
        cSkirtDark  = 0x2B2B30, // jagged charcoal-black feather tutu skirt
        cSkirtMid   = 0x45434A, // layered dark feather sheen
        cChoker     = 0x28262F, // choker, wrist/ankle straps, dark clips
        cClipGray   = 0x5E5B62, // bandage-style hairclip
        cTamaGold   = 0xF5D264, // yellow Tamagotchi pet at waist
        cWing       = 0xFFFFFF, // crisp white angel wings
        cWingShade  = 0xDCE8F6, // soft ice-blue wing feather shadow
        cSkin       = 0xFFE8DA
    };
    float swing=run*sinf(phase)*(1+.28f*run), lift=run*fabsf(cosf(phase));
    float reach=act ? sinf(phase) : 0;
    float shyPanic=(act==23) ? fminf(1.f,reach*1.75f) : 0.f;
    float jump=(act==14) ? .26f*reach : (act==20 ? .09f*reach*fabsf(sinf(phase*7.f)) : 0.f);
    float sit=(act==15) ? fminf(1.f,reach*2.2f) : (act==17 ? fminf(1.f,reach*1.65f) : 0.f);
    float patTap=(act==13) ? reach*reach : 0.f;
    float tremor=(act==23 ? .048f*shyPanic*sinf(phase*22.f) : act==12 ? .028f*sinf(phase*16.f) : 0.f);
    s->bob=lift*.074f+jump-0.54f*sit-0.06f*patTap+(act==18?.07f*reach:0.f);
    s->offset=P(tremor,0,0);

    // 1. Torso: white collared school blouse + black choker + bright crimson-red diagonal necktie + pink backpack straps
    ball(s,P(0,1.42,0),.46,.49,.32,cShirt);
    ball(s,P(0,1.74,0),.27,.082,.24,cChoker); // black choker
    // Bright RED necktie fluttering slightly diagonally like official art
    ball(s,P(.01,1.65,.30),.072,.068,.045,cRedTie);
    linkPart(s,P(.02,1.62,.31),P(.12,1.28,.36),.068f,cRedTie);
    linkPart(s,P(.12,1.28,.36),P(.22,1.16,.38),.076f,cRedTie);
    ball(s,P(.25,1.12,.38),.055,.045,.032,cRedTie);
    // Cute tiny white/gold glint dot on red tie
    ball(s,P(.10,1.38,.41),.025,.025,.018,cShirt);
    // Pink backpack straps over both shoulders
    for (int f=-1;f<=1;f+=2) {
        linkPart(s,P(.24f*f,1.70f,.14f),P(.27f*f,1.28f,.28f),.048f,cPinkMain);
        linkPart(s,P(.24f*f,1.70f,.14f),P(.26f*f,1.64f,-.22f),.048f,cPinkMain);
        linkPart(s,P(.26f*f,1.64f,-.22f),P(.26f*f,1.24f,-.26f),.048f,cPinkMain);
    }
    // Tiny yellow charm hanging off her right strap
    linkPart(s,P(-.27f,1.34f,.31f),P(-.22f,1.18f,.35f),.024f,cTamaGold);

    // 2. Cute Pink Square Backpack on back + BIG fluffy white Delusion Angel wings sprouting from backpack!
    ball(s,P(0,1.36f,-.44f),.36,.34,.22,cPinkMain);
    ball(s,P(0,1.25f,-.56f),.29,.18,.12,cPinkLight); // backpack front pocket highlight
    ball(s,P(0,1.56f,-.46f),.24,.09,.15,cPinkMain);  // backpack top flap
    float wingFlap=0.18f*sinf(phase*3.f)*(run>0.05f || act==14 || act==16 || act==21 ? 1.f : 0.f)
        +(act==14 ? .42f*reach : 0.f)
        +(act==25 ? .65f*reach*sinf(phase*6.f) : 0.f)
        +(act==23 ? .32f*shyPanic*sinf(phase*18.f) : 0.f)
        +(act==18 ? .30f*reach : 0.f)
        -(act==15 ? .35f*sit : 0.f);
    for (int f=-1;f<=1;f+=2) {
        V wRoot=P(.22f*f,1.34f,-.44f);
        // Sweeping large upper feather plume (clearly visible from BOTH front 3/4 and back views!)
        V wUpMid=P((.78f+.10f*wingFlap)*f,1.46f+.12f*wingFlap,-.68f);
        V wUpTip=P((1.22f+.16f*wingFlap)*f,1.64f+.20f*wingFlap,-.82f);
        Ring wUpper[]={{wRoot,.10,.075,cWing},{wUpMid,.19,.085,cWing},{wUpTip,.042,.025,cWingShade}};
        sweep(s,wUpper,3,P(0,1,0),10);
        // Middle wide scalloped feather
        V wMid2=P((.70f+.08f*wingFlap)*f,1.22f+.07f*wingFlap,-.66f);
        V wMidTip=P((1.05f+.12f*wingFlap)*f,1.26f+.12f*wingFlap,-.78f);
        Ring wMidWing[]={{wRoot+P(0,-.06,0),.09,.065,cWing},{wMid2,.16,.07,cWing},{wMidTip,.034,.022,cWingShade}};
        sweep(s,wMidWing,3,P(0,1,0),9);
        // Lower cute feather
        V wLow=P((.54f+.06f*wingFlap)*f,1.02f+.04f*wingFlap,-.62f);
        V wLowTip=P((.78f+.08f*wingFlap)*f,0.98f+.06f*wingFlap,-.72f);
        Ring wLower[]={{wRoot+P(0,-.12,0),.075,.055,cWing},{wLow,.12,.055,cWing},{wLowTip,.028,.02,cWingShade}};
        sweep(s,wLower,3,P(0,1,0),8);
    }

    // 3. Signature Waist Belt + HUGE Mint Polka-Dot Bow + Yellow Tamagotchi Pet!
    ball(s,P(0,1.10f,.02f),.46,.10,.34,cShoeSole); // pale belt band
    // Black backing bow + bright mint polka-dot bow loops + white polka dots + yellow Tamagotchi center!
    for (int f=-1;f<=1;f+=2) {
        V wbRoot=P(-.04f,1.09f,.38f);
        V wbOut=wbRoot+P(.24f*f,.04f*f,.02f);
        ball(s,wbOut+P(0,.05f,-.03f),.13,.10,.05,cChoker);     // black bow accent behind
        ball(s,wbOut,.135,.098,.058,cAquaBow);                 // bright mint bow wing
        ball(s,wbOut+P(.04f*f,.02f,.052f),.024,.024,.016,cShirt); // white polka dot
        ball(s,wbOut+P(-.03f*f,-.03f,.052f),.022,.022,.016,cShirt);
    }
    ball(s,P(-.04f,1.08f,.44f),.095,.115,.052,cTamaGold); // yellow Tamagotchi body
    ball(s,P(-.04f,1.10f,.485f),.058,.052,.020,cPinkLight); // pink screen

    // 4. Jagged Fluffy Charcoal-Black Feather Tutu Skirt!
    Ring skirtCore[]={
        {P(0,1.10,0),.46,.35,cSkirtDark},
        {P(0,.96,0),.58,.46,cSkirtDark},
        {P(0,.84,0),.64,.50,cSkirtMid}
    };
    sweep(s,skirtCore,3,P(0,0,1),16);
    // Layered spiky feather petals flaring out all around the skirt circumference
    for (int k=0;k<12;k++) {
        float ang=k*(float)(2.0*M_PI/12.0)+0.15f;
        float ca=cosf(ang), sa=sinf(ang);
        float flare=(k%2==0) ? 0.80f : 0.72f;
        float yOff=(k%2==0) ? 0.86f : 0.94f;
        V base=P(ca*.46f,yOff+.08f,sa*.36f);
        V tip=P(ca*flare,yOff-.07f,sa*(flare*.82f));
        int fc=(k%3==0) ? cSkirtMid : cSkirtDark;
        Ring petal[]={{base,.16,.11,fc},{base*.4f+tip*.6f,.13,.08,fc},{tip,.015,.015,cSkirtDark}};
        sweep(s,petal,3,P(0,1,0),7);
    }

    // 5. Legs (Pink garter straps + cat pouch + white stocking on viewer-left; bare leg + black ring/mint bow on viewer-right;
    //          BOTH legs in fluffy PINK-AND-WHITE STRIPED LEG WARMERS + PINK/ICE-WHITE PLATFORM MARY JANES!)
    //    & Jointless chibi arms with WHITE PUFFY SLEEVES + PINK-AND-WHITE STRIPED ARM WARMERS!
    for (int sign=-1;sign<=1;sign+=2) {
        float f=sign, step=f*swing, rise=run*MAX(0,f*cosf(phase));
        V hip=P(f*.235,.86,0);
        V standKnee=P(f*.24,.56+.17*rise,.32*step+.09*rise);
        V standFoot=P(f*.24,.235+.26*rise-lift*.074f,.56*step);
        V sitKnee=(act==15) ? P(f*.29f,.92f,.52f) : P(f*.38f,.84f,.44f);
        V sitFoot=(act==15) ? P(f*.32f,.72f,.82f) : P(f*.46f,.76f,.86f);
        V knee=standKnee+(sitKnee-standKnee)*sit;
        V foot=standFoot+(sitFoot-standFoot)*sit;

        if (sign==-1) {
            // Viewer-left leg (Chinatsu's right leg): bare upper thigh + double PINK garter straps + pink cat pouch + white stocking!
            linkPart(s,hip,knee,.160,cSkin);
            // Double pink thigh straps clearly below feather skirt
            V g1=.55f*hip+.45f*knee, g2=.34f*hip+.66f*knee;
            linkPart(s,g1+P(0,.03,0),g1+P(0,-.03,0),.172,cPinkMain);
            linkPart(s,g2+P(0,.03,0),g2+P(0,-.03,0),.172,cPinkMain);
            // Cute pink cat-ear pouch on outer thigh
            V pouch=.45f*hip+.55f*knee+P(-.17f,0,.04f);
            ball(s,pouch,.082,.105,.068,cPinkMain);
            ball(s,pouch+P(-.03,.095,0),.032,.042,.028,cPinkMain);
            ball(s,pouch+P(.03,.095,0),.032,.042,.028,cPinkMain);
            // White stocking from lower thigh over knee down into leg warmer
            V sockTop=.22f*hip+.78f*knee;
            linkPart(s,sockTop,knee,.155,cShirt);
            ball(s,knee,.152,.148,.150,cShirt);
            linkPart(s,knee,.48f*knee+.52f*foot,.140,cShirt);
        } else {
            // Viewer-right leg (Chinatsu's left leg): bare skin thigh & knee + black calf strap w/ tiny mint bow!
            linkPart(s,hip,knee,.160,cSkin);
            ball(s,knee,.148,.145,.148,cSkin);
            V warmTop=.52f*knee+.48f*foot;
            linkPart(s,knee,warmTop,.136,cSkin);
            V ringP=.72f*knee+.28f*foot;
            linkPart(s,ringP+P(0,.028,0),ringP+P(0,-.028,0),.152,cChoker);
            ball(s,ringP+P(.11f,-.01f,.09f),.060,.045,.038,cAquaBow); // tiny mint bow on strap
        }
        // BOTH legs wear iconic fluffy PINK-AND-WHITE STRIPED LEG WARMERS!
        V w0=.48f*knee+.52f*foot, w1=.36f*knee+.64f*foot, w2=.24f*knee+.76f*foot, w3=.12f*knee+.88f*foot, w4=foot+P(0,.04f,0);
        Ring warmer[]={
            {w0,.168,.168,cPinkMain},
            {w1,.184,.184,cPinkLight},
            {w2,.198,.198,cPinkMain},
            {w3,.210,.210,cPinkLight},
            {w4,.216,.216,cPinkMain}
        };
        sweep(s,warmer,5,P(0,0,1),12);

        // Chunky PINK & ICE-WHITE Platform Mary Jane Idol Shoes!
        ball(s,foot+P(0,.008,.068),.200,.192,.275,cPinkShoe);       // berry-pink shoe upper
        ball(s,foot+P(0,-.116,.070),.212,.098,.286,cShoeSole);      // chunky pale ice-white platform sole
        linkPart(s,foot+P(-.14,.065,.15),foot+P(.14,.065,.15),.032,cShoeSole); // pale Mary Jane strap

        // Jointless chibi arms with Chinatsu's unique composer + shy idol choreography!
        V shoulder=P(.43*f,1.59,0);
        V paw=P(.65*f,1.06+.25*fabsf(step),.15-.52*step);
        if(act==12) {
            // Nervous tight cling!
            paw=P(.40f*f,1.46f+.06f*f*sinf(phase*14.f),.84f+.10f*reach);
        }
        if(act==13) {
            // Composer crisp downward beat-tap!
            if (sign==-1) {
                V tapPaw=P(-.40f,.84f,.58f);
                paw=paw+(tapPaw-paw)*patTap;
            } else {
                paw+=P(.06f,.14f,.12f)*patTap;
            }
        }
        if(act==14) {
            // Idol stage heart/cheer jump — both arms arch high & wide in joyful stage cheer!
            V cheerPaw=P(.50f*f,2.14f,.48f);
            paw=paw+(cheerPaw-paw)*reach;
        }
        if(act==16) {
            // Energetic idol wave on right + cute hand-on-hip pose on left!
            if (sign==1) paw+=wave(phase);
            else {
                V hipPaw=P(-.52f,1.26f,.20f);
                paw=paw+(hipPaw-paw)*reach;
            }
        }
        if(act==18) {
            // Late-night composer big arms-up stretch!
            V stretchPaw=P(.58f*f,2.20f,.10f);
            paw=paw+(stretchPaw-paw)*reach;
        }
        if(act==19) {
            // Signature Composer Air-Keyboard! Rapid alternating synth-key playing in front of chest!
            float keyTap=.13f*sinf(phase*11.f+f*1.6f);
            V keyPaw=P(.28f*f,1.38f+keyTap,.76f);
            paw=paw+(keyPaw-paw)*reach;
        }
        if(act==20) {
            // Idol Glowstick Cheer (打Call)! Alternating enthusiastic vertical arm pumps with glowing idol lightsticks!
            float pump=.36f*sinf(phase*7.f+f*1.5f);
            V callPaw=P(.54f*f,1.62f+pump,.66f);
            paw=paw+(callPaw-paw)*reach;
        }
        if(act==21) {
            // Stage twirl ponytail showcase — arms poised out gracefully
            V twirlPaw=P(.78f*f,1.30f,.24f);
            paw=paw+(twirlPaw-paw)*reach;
        }
        if(act==22 && sign==1) {
            // Melody-inspiration chin touch!
            V thinkPaw=P(.24f,1.88f,.64f);
            paw=paw+(thinkPaw-paw)*reach;
        }
        if(act==23) {
            // ICONIC Chinatsu Social-Anxiety Face Cover & Shiver ("好紧张想找条地缝！")
            V coverPaw=P(.27f*f,2.16f+.04f*f*sinf(phase*18.f),.94f);
            paw=paw+(coverPaw-paw)*shyPanic;
        }
        if(act==24 && sign==-1) {
            // Reaching up to adjust her triangle hairpin!
            V clipPaw=P(-.46f,2.22f,.60f);
            paw=paw+(clipPaw-paw)*reach;
        }
        if(act==25) {
            // Wing-flap & bow bounce showcase
            V wingPaw=P(.76f*f,1.24f,.20f);
            paw=paw+(wingPaw-paw)*reach;
        }
        if(sit>0.01f) {
            // act==15 curled up hugging knees; act==17 shyly covering lower cheeks!
            V sitPaw=(act==17) ? P(.28f*f,1.82f,.64f) : P(.26f*f,.98f,.64f);
            paw=paw+(sitPaw-paw)*sit;
        }
        // Puffy white short sleeve at shoulder -> bare upper-arm sliver -> striped pink-white arm warmer -> cute hand!
        ball(s,shoulder+P(.06*f,-.04,.02),.230,.205,.205,cShirt);
        V slvEnd=shoulder*0.64f+paw*0.36f;
        V warmStart=shoulder*0.50f+paw*0.50f;
        V warmMid1=shoulder*0.34f+paw*0.66f;
        V warmMid2=shoulder*0.18f+paw*0.82f;
        V wrist=shoulder*0.06f+paw*0.94f;
        linkPart(s,shoulder,slvEnd,.170f,cShirt);
        linkPart(s,slvEnd,warmStart,.106f,cSkin);
        linkPart(s,warmStart,warmMid1,.132f,cPinkMain);
        linkPart(s,warmMid1,warmMid2,.138f,cPinkLight);
        linkPart(s,warmMid2,wrist,.144f,cPinkMain);
        ball(s,warmStart,.120,.115,.115,cChoker); // thin black arm-warmer strap
        ball(s,paw,.175,.170,.162,cSkin);
        if(act==20 && reach>0.12f) {
            // Glowing mint-aqua & pink idol cheer glowsticks held in her hands!
            int stickCol=(sign<0) ? cAquaBow : cPinkMain;
            V tip=paw+P(.14f*f,.46f*reach,.16f*reach);
            linkPart(s,paw+P(0,-.08f,0),paw+P(.02f*f,.05f,.02f),.048f,cChoker);
            linkPart(s,paw+P(.02f*f,.05f,.02f),tip,.062f,stickCol);
            ball(s,tip,.072f,.072f,.072f,0xFFFFFF);
        }
    }

    // 6. Head transform (creamy pale pistachio-green -> dusty sage-mint gradient hair!)
    s->cs=cosf(headYaw); s->sn=sinf(headYaw);
    float headTilt=0.f;
    if(act==22) headTilt=.34f*reach*(.85f+.15f*sinf(3*phase));
    else if(act==16) headTilt=.14f*reach;
    else if(act==19) headTilt=.16f*reach*sinf(phase*5.f); // musical beat head bob while playing keyboard!
    else if(act==24) headTilt=-.18f*reach;
    if(fabsf(headTilt)>0.001f) {
        s->tiltSin=sinf(headTilt); s->tiltCos=cosf(headTilt);
    }
    float h=2.55-.11f*shyPanic+.035f*lift-(act==15?.22f:.14f)*sit+(act==18?.10f:0.f)*reach-0.11f*patTap;

    // Head base (creamy pistachio top) & porcelain face
    ball(s,P(0,h,-.10),1.06,1.02,.94,cHairTop);
    ball(s,P(0,h-.165,.28),.915,.798,.730,cSkin);

    // Fluffy curly shoulder-length wavy rear & side hair fading from creamy pistachio -> sage-mint -> lavender tips!
    for(int f=-1;f<=1;f+=2) {
        for(int j=0;j<4;j++) {
            float a=j*.46f, xx=f*cosf(a), zz=-sinf(a);
            V p=P(xx,h,zz);
            // Outward fluffy curls at shoulder level (super iconic in official art!)
            Ring lock[]={
                {P(xx*.65,h+.64,zz*.68),.02,.02,cHairTop},
                {p+P(-xx*.08,.18,.02),.31,.31,cHairTop},
                {p+P(-xx*.06,-.12,0),.33,.34,cHairMid},
                {p+P(-xx*.02,-.42,-.04),.32,.32,cHairEnd},
                {p+P(xx*.16,-.70,-.08),.27,.26,cHairEnd},
                {p+P(xx*.34,-.84-.10*swing*f,-.14-.08*lift),.004,.004,cHairTip}
            };
            sweep(s,lock,6,P(0,0,1),10);
        }
        // Soft curved face-framing cheek locks flaring slightly outward at chin
        Ring cheek[]={
            {P(.56*f,h+.72,.30),.02,.02,cHairTop},
            {P(.77*f,h+.34,.49),.23,.25,cHairTop},
            {P(.84*f,h+.04,.53),.22,.24,cHairMid},
            {P(.83*f,h-.30,.52),.20,.22,cHairEnd},
            {P(.88*f,h-.58,.52),.15,.15,cHairEnd},
            {P(.98*f,h-.74,.48),.003,.003,cHairTip}
        };
        sweep(s,cheek,6,P(0,0,1),12);

        // Prismatic aqua-mint + golden-yellow + coral-pink eyes (matched directly to official art!)
        float ex=.348f*f;
        if((act==15 && sit>.35f) || act==14 || (act==17 && sit>.35f) || shyPanic>.45f || (act==18 && reach>.45f)) {
            for(int j=0;j<6;j++) {
                float a=j/6.f, b=(j+1)/6.f;
                linkPart(s,cheekPoint(ex-.145+.29*a,-.19+.055*sin(a*M_PI),h,.018),
                         cheekPoint(ex-.145+.29*b,-.19+.055*sin(b*M_PI),h,.018),.027,cChoker);
            }
        } else {
            oval(s,h,ex,-.19,.196,.252,.019,0x273634);     // crisp dark lash outline
            oval(s,h,ex,-.218,.172,.218,.028,0x6BC8B4);    // bright aqua-mint upper iris
            oval(s,h,ex,-.162,.100,.140,.036,0x294B47);    // teal pupil
            oval(s,h,ex,-.342,.122,.078,.040,0xF4DF6E);    // glowing golden-yellow lower iris
            oval(s,h,ex+.045*f,-.325,.058,.050,.042,0xF68BA8); // prismatic coral-pink inner glint!
            oval(s,h,ex-.062,-.098,.056,.064,.044,0xFFFFFF); // crisp white highlight
            linkPart(s,cheekPoint(ex+.120*f,-.055,h,.02),cheekPoint(ex+.238*f,.020,h,.015),.027,0x273634);
        }
        // Soft peachy blush (extra rosy when shy/panicked!) + cute shy open/cat mouth
        float blushMul=(act==17 || act==23) ? (1.f+.52f*reach) : 1.f;
        oval(s,h,.50*f,-.465,.110*blushMul,.052*blushMul,.016,0xFFA7B8);
        for(int j=0;j<5;j++) {
            float a=j*M_PI/5, b=(j+1)*M_PI/5;
            linkPart(s,P(f*(.052-.052*cos(a)),h-.425-.030*sin(a),.956),
                     P(f*(.052-.052*cos(b)),h-.425-.030*sin(b),.956),.014,0x6E343C);
        }
    }

    // Center-parted wispy creamy-pistachio bangs (showing subtle forehead parting just like official art!)
    static const float bx[5]={-0.56f,-0.28f,0.02f,0.32f,0.58f};
    static const float tipY[5]={0.08f,0.14f,0.02f,0.12f,0.06f};
    static const float swayB[5]={-0.06f,-0.04f,0.03f,0.05f,0.07f};
    for(int i=0;i<5;i++) {
        float x=bx[i], z=.955f-.50f*x*x;
        float w=(i==2) ? 0.145f : 0.175f; // delicate center lock + parted side bangs
        Ring bang[]={
            {P(.15*x,h+1.04,-.02),.04,.05,cHairTop},
            {P(.55*x,h+.90,.44),.18,.195,cHairTop},
            {P(.86*x,h+.62,z-.21),w+.02f,.185,cHairTop},
            {P(x,h+.44,z-.07),w,.140,cHairTop},
            {P(x+swayB[i]*.5f,h+.26,z-.01),w*.86f,.102,cHairTop},
            {P(x+swayB[i],h+tipY[i]+.08f,z+.030),w*.68f,.066,cHairMid},
            {P(x+swayB[i]*1.3f,h+tipY[i],z+.034),.002,.002,cHairMid}
        };
        sweep(s,bang,7,P(0,0,1),12);
    }

    // Official Hairpins (matched directly to standing art!):
    float clipJitter=(act==24 || act==25) ? .06f*reach*sinf(phase*5.f) : 0.f;
    // Viewer-left (Chinatsu's right temple): tiny dark triangle hairpin
    V tri=P(-.42f,h+.34f+clipJitter,.99f);
    linkPart(s,tri+P(-.06,-.04,.02),tri+P(.07,0,.04),.024f,cChoker);
    linkPart(s,tri+P(-.06,.05,.02),tri+P(.07,0,.04),.024f,cChoker);
    linkPart(s,tri+P(-.06,-.04,.02),tri+P(-.06,.05,.02),.024f,cChoker);
    // Viewer-right (Chinatsu's left temple): stacked trio — tiny cat/crown clip + X-clip + dark-gray bandage pill clip!
    V rc=P(.42f,h+.28f+clipJitter,.99f);
    // Bandage pill clip (bottom, most prominent)
    linkPart(s,rc+P(-.11,-.07,.03),rc+P(.11,-.07,-.01),.038f,cClipGray);
    ball(s,rc+P(0,-.07,.055),.030,.026,.020,cHairTop);
    // Thin X-clip (middle)
    linkPart(s,rc+P(-.09,.04,.03),rc+P(.09,.12,-.01),.020f,cClipGray);
    linkPart(s,rc+P(-.09,.12,.03),rc+P(.09,.04,-.01),.020f,cClipGray);
    // Tiny top dark accent clip
    linkPart(s,rc+P(-.07,.20,.02),rc+P(.07,.20,-.01),.028f,cChoker);

    // 7. ICONIC HIGH SIDE-PONYTAIL + SHARP POINTED AQUA RIBBON BOW (on viewer's right / Chinatsu's left!)
    float wag=(act==21) ? sinf(phase) : 0.f;
    float bowBounce=(act==25) ? .20f*reach*sinf(phase*5.f) : 0.f;
    V tieRoot=P(.68f,h+.64f,-.16f);

    // Pointed geometric aqua-mint ribbon sticking sharply up-left like official standing art (safe top margin on jump!)
    Ring topBlade[]={
        {tieRoot,.05,.045,cAquaDark},
        {tieRoot+P(-.08f,.22f+bowBounce,.04f),.15,.08,cAquaBow},
        {tieRoot+P(-.20f,.43f+bowBounce,.06f),.09,.05,cAquaBow},
        {tieRoot+P(-.32f,.59f+bowBounce,.06f),.006,.006,0xA8F7E3}
    };
    sweep(s,topBlade,4,P(0,0,1),10);
    Ring sideBlade[]={
        {tieRoot,.05,.045,cAquaDark},
        {tieRoot+P(.18f,.10f+bowBounce,-.06f),.14,.075,cAquaBow},
        {tieRoot+P(.24f,-.12f,-.12f),.12,.06,cAquaDark},
        {tieRoot+P(.18f,-.36f,-.16f),.006,.006,cAquaBow}
    };
    sweep(s,sideBlade,4,P(0,0,1),10);
    ball(s,tieRoot+P(.02f,.03f,.04f),.10,.10,.09,cAquaBow);

    // High wavy creamy-pistachio -> dusty sage-mint -> lavender-tip side-ponytail cascading neatly!
    static const float ponyR[]={.12,.20,.27,.30,.30,.29,.27,.25,.23,.21,.19,.17,.15,.12,.08,.004};
    Ring pony[16], ponySub[11];
    V pp=tieRoot+P(.08f,.06f,-.06f);
    for (int i=0;i<=15;i++) {
        float t=i/15.f;
        if (i) {
            int joint=MIN(2,(i-1)/5);
            simd_float2 bend={0,0};
            if (motion) {
                simd_float2 prev=joint ? motion->angle[joint-1] : bend;
                bend=prev+(motion->angle[joint]-prev)*((i-5*joint)/5.f);
            }
            float idle=motion ? motion->sway.x*cosf(1.4f*t)-motion->sway.y*sinf(1.4f*t) : 0.f;
            float waveSw=wag*sinf(4.f*phase-1.8f*t)+.35f*run*sinf(phase-2.0f*t);
            float swayX=fminf(1.0f,fmaxf(-1.0f,0.35f*idle+0.62f*waveSw+0.45f*bend.x));
            float archOut=(t<0.28f) ? (0.115f*(1.f-t/0.28f)) : 0.015f;
            float dx=archOut+0.048f*sinf(t*5.5f)+0.052f*swayX;
            float dy=(t<0.18f ? (0.06f-0.38f*t) : -0.145f)+0.035f*fabsf(bend.y)+(act==14 ? .045f*reach : 0.f);
            float dz=(-0.055f-0.032f*cosf(t*5.0f)+0.04f*bend.y);
            pp+=P(dx,dy,dz);
        }
        // Official creamy-pistachio top fading smoothly into dusty sage-mint lower curls & lavender tip!
        int col=(i<=4) ? cHairTop : (i<=8 ? cHairMid : (i<=13 ? cHairEnd : cHairTip));
        pony[i]=(Ring){pp,ponyR[i],ponyR[i]*.92f,col};
        if (i<11) {
            float st=i/10.f;
            V sp=pp+P(-.10f+.05f*sinf(st*5.f),-.06f,-.12f-.04f*st);
            float sr=ponyR[i+2]*0.66f*(1.f-0.25f*st);
            if (i==10) sr=0.004f;
            int scol=(i<=3) ? cHairMid : (i<=8 ? cHairEnd : cHairTip);
            ponySub[i]=(Ring){sp,sr,sr*.90f,scol};
        }
    }
    sweep(s,pony,16,P(0,0,1),14);
    sweep(s,ponySub,11,P(0,0,1),10);
}

static void drawGroundShadow(uint32_t *pixel, int n, int kind, float bob, float cs, float sn) {
    if (gShadowStrength <= 0.005) return;
    // Adjustable soft ground-plane contact shadow scaling from subtle (1%) to bold wide drop shadow (100%).
    BOOL animalKind=(kind!=0 && kind!=9);
    float sh=(float)gShadowStrength;
    float sc=0.214f*(1.f-0.095f*(float)gOutlineWidth-0.03f*sh);
    float gx=animalKind ? -0.10f*sn : 0.f;
    float gz=animalKind ? -0.10f*cs : 0.f;
    float gy=(animalKind ? 0.10f : 0.04f)-1.88f+0.14f*sh;
    float cx=n*(.5f+gx*sc);
    float olPad=(gOutlineWidth>0.005) ? (float)n*(0.003f+0.020f*(float)gOutlineWidth) : 0.f;
    float cy=n*(.5f-(.891f*gy-.454f*gz)*sc)+olPad;
    float lift=fmaxf(0.f,bob-(animalKind?.05f:.02f));
    float sitBoost=fmaxf(0.f,-bob)*0.24f;
    float scale=1.f/(1.f+lift*.75f);
    // Dramatic size & opacity range so 100% max shadow is big, rich, and unmistakable!
    float rx=n*(animalKind?.23f:.21f)*(0.65f+1.25f*sh)*(scale+sitBoost)+olPad*.45f;
    float ry=n*(animalKind?.092f:.085f)*(0.65f+1.45f*sh)*(scale+sitBoost*0.6f)+olPad*.30f;
    // Clamp softly inside canvas boundaries so even huge 100% shadows fade smoothly to 0 before any border!
    float maxRx=fminf(cx, (float)(n-1)-cx)/1.38f;
    float maxRy=fminf(cy, (float)(n-1)-cy)/1.38f;
    rx=fminf(rx, fmaxf(4.f, maxRx));
    ry=fminf(ry, fmaxf(3.f, maxRy));
    float peak=fminf(0.88f, (0.24f+0.64f*sh)*scale);
    int x0=MAX(0,(int)floorf(cx-rx*1.38f)), x1=MIN(n-1,(int)ceilf(cx+rx*1.38f));
    int y0=MAX(0,(int)floorf(cy-ry*1.38f)), y1=MIN(n-1,(int)ceilf(cy+ry*1.38f));
    float invRx=1.f/fmaxf(1.f,rx), invRy=1.f/fmaxf(1.f,ry);
    for(int y=y0;y<=y1;y++){
        float dy=(y+.5f-cy)*invRy, dy2=dy*dy;
        uint32_t *pr=pixel+y*n;
        for(int x=x0;x<=x1;x++){
            if(pr[x]) continue;
            float dx=(x+.5f-cx)*invRx;
            float d2=dx*dx+dy2;
            if(d2>=1.90f) continue;
            float edgeTaper=fminf(1.f,(1.90f-d2)/0.65f);
            float a=peak*expf(-1.45f*d2)*edgeTaper;
            if(a<.004f) continue;
            uint32_t ia=(uint32_t)(a*255.f+.5f);
            // Rich soft charcoal-brown shadow (#18100D) premultiplied RGBA (little-endian ABGR)
            uint32_t r=(0x18*ia)/255u, g=(0x10*ia)/255u, b=(0x0D*ia)/255u;
            pr[x]=(ia<<24)|(b<<16)|(g<<8)|r;
        }
    }
}

// Exact O(N) 1D squared Euclidean distance transform (Felzenszwalb & Huttenlocher)
static void edt1d(const float *f, float *d, int *v, float *z, int n) {
    int k = 0;
    v[0] = 0;
    z[0] = -1e20f;
    z[1] = 1e20f;
    for (int q = 1; q < n; q++) {
        float fq = f[q];
        float s;
        while (1) {
            int vk = v[k];
            s = ((fq + (float)(q * q)) - (f[vk] + (float)(vk * vk))) / (float)(2 * (q - vk));
            if (s > z[k]) break;
            if (--k < 0) { k = 0; break; }
        }
        if (k == 0 && s <= z[0]) {
            v[0] = q;
            z[0] = -1e20f;
            z[1] = 1e20f;
        } else {
            k++;
            v[k] = q;
            z[k] = s;
            z[k + 1] = 1e20f;
        }
    }
    k = 0;
    for (int q = 0; q < n; q++) {
        while (z[k + 1] < (float)q) k++;
        int diff = q - v[k];
        d[q] = (float)(diff * diff) + f[v[k]];
    }
}

static void applyOutlinePass(const Scene *s, int n, double width) {
    if (width <= 0.005 || s->minX > s->maxX || s->minY > s->maxY) return;
    // 1) Crisp internal depth-contour ink lines scaling smoothly with width
    int edge = MAX(1, (int)roundf((float)n * (0.0055f + 0.013f * (float)width)));
    int y0 = MAX(edge, s->minY - edge), y1 = MIN(n - 1 - edge, s->maxY + edge);
    int x0 = MAX(edge, s->minX - edge), x1 = MIN(n - 1 - edge, s->maxX + edge);
    int rowOff = edge * n;
    uint32_t outline = shade(ink, .94f);
    for (int y = y0; y <= y1; y++) {
        const float *dr = s->depth + y * n;
        uint32_t *pr = s->pixel + y * n;
        for (int x = x0; x <= x1; x++) {
            float z = dr[x];
            if (z < -50.f) continue;
            float near = fmaxf(fmaxf(dr[x - edge], dr[x + edge]), fmaxf(dr[x - rowOff], dr[x + rowOff]));
            if (edge > 1) {
                float near1 = fmaxf(fmaxf(dr[x - 1], dr[x + 1]), fmaxf(dr[x - n], dr[x + n]));
                near = fmaxf(near, near1);
            }
            if (near - z > .29f) pr[x] = outline;
        }
    }
    // 2) Smooth circular anti-aliased outer silhouette outline via O(N^2) exact 2D EDT
    // Scales smoothly from thin (~1px) at 1% up to bold sticker (~17px at 288px / ~7px at 116px) at 100%!
    float outerR = fmaxf(1.0f, (float)n * (0.006f + 0.052f * (float)width));
    int ir = (int)ceilf(outerR + 1.0f);
    int oy0 = MAX(0, s->minY - ir), oy1 = MIN(n - 1, s->maxY + ir);
    int ox0 = MAX(0, s->minX - ir), ox1 = MIN(n - 1, s->maxX + ir);
    int bw = ox1 - ox0 + 1, bh = oy1 - oy0 + 1;
    if (bw <= 0 || bh <= 0) return;

    const float inf = 1e6f;
    float *colD2 = malloc((size_t)bw * bh * sizeof(float));
    float *rowOut = malloc((size_t)bw * sizeof(float));
    int *v = malloc((size_t)bw * sizeof(int));
    float *z = malloc((size_t)(bw + 1) * sizeof(float));
    if (!colD2 || !rowOut || !v || !z) {
        free(colD2); free(rowOut); free(v); free(z);
        return;
    }
    // Pass 1: 1D vertical squared distance to foreground in O(bw*bh)
    for (int bx = 0; bx < bw; bx++) {
        int gx = ox0 + bx;
        int dist = 100000;
        for (int by = 0; by < bh; by++) {
            if (s->depth[(oy0 + by) * n + gx] > -50.f) dist = 0;
            else if (dist < 100000) dist++;
            colD2[by * bw + bx] = dist < 100000 ? (float)(dist * dist) : inf;
        }
        dist = 100000;
        for (int by = bh - 1; by >= 0; by--) {
            if (s->depth[(oy0 + by) * n + gx] > -50.f) dist = 0;
            else if (dist < 100000) dist++;
            if (dist < 100000) {
                float d2 = (float)(dist * dist);
                if (d2 < colD2[by * bw + bx]) colD2[by * bw + bx] = d2;
            }
        }
    }
    // Pass 2: 1D horizontal exact parabolic EDT + anti-aliased warm-brown ink paint
    float maxD2 = (outerR + 0.6f) * (outerR + 0.6f);
    const uint32_t baseR = 0x32, baseG = 0x1D, baseB = 0x16;
    for (int by = 0; by < bh; by++) {
        edt1d(colD2 + by * bw, rowOut, v, z, bw);
        int gy = oy0 + by;
        const float *dr = s->depth + gy * n;
        uint32_t *pr = s->pixel + gy * n;
        for (int bx = 0; bx < bw; bx++) {
            int gx = ox0 + bx;
            if (dr[gx] > -50.f) continue; // inside silhouette
            float d2 = rowOut[bx];
            if (d2 <= maxD2) {
                float dist = sqrtf(d2);
                float cov = fminf(1.f, fmaxf(0.f, outerR + 0.55f - dist));
                uint32_t ia = (uint32_t)(cov * 255.f + 0.5f);
                if (ia > 0) {
                    uint32_t r = (baseR * ia) / 255u;
                    uint32_t g = (baseG * ia) / 255u;
                    uint32_t b = (baseB * ia) / 255u;
                    pr[gx] = (ia << 24) | (b << 16) | (g << 8) | r;
                }
            }
        }
    }
    free(colD2); free(rowOut); free(v); free(z);
}

NSImage *TigerRenderLook(int kind, double yaw,double headYaw,const TigerTail *motion,double phase,double run,int act,int n){
    NSBitmapImageRep *rep=[[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:n pixelsHigh:n
        bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:n*4 bitsPerPixel:32];
    if (!rep) return nil;
    size_t count=(size_t)n*n;
    size_t bytes=count*sizeof(float);
    BOOL onMain=NSThread.isMainThread;
    static float *scratchDepth;
    static size_t scratchCount;
    float *depth=NULL;
    if (onMain) {
        if (scratchCount<count) {
            float *grown=realloc(scratchDepth,bytes);
            if (!grown) return nil;
            scratchDepth=grown;
            scratchCount=count;
        }
        depth=scratchDepth;
    } else {
        depth=malloc(bytes);
        if (!depth) return nil;
    }
    BOOL isAnimal=(kind!=0 && kind!=9);
    Scene s={depth,(uint32_t *)rep.bitmapData,n,n,-1,n,-1,cos(yaw),sin(yaw),0,0,0,0,0,P(0,0,0),isAnimal};
    // A single unoutlined pose and its Z buffer suffice for all tail-only
    // frames (both idle sway and spring settle) at any desktop or stage size.
    static NSMutableData *base;
    static double bodyAngle,headAngle,baseOutline,baseShadow;
    static int baseMinX,baseMaxX,baseMinY,baseMaxY;
    float bob=0;
    BOOL reuse=!kind && motion && !run && (!act || act==21) && n<=288 && onMain;
    if (reuse && base.length==2*bytes && bodyAngle==yaw && headAngle==headYaw &&
        fabs(baseOutline-gOutlineWidth)<1e-4 && fabs(baseShadow-gShadowStrength)<1e-4) {
        memcpy(s.depth,base.bytes,bytes);
        memcpy(s.pixel,(const char *)base.bytes+bytes,bytes);
        s.minX=baseMinX; s.maxX=baseMaxX;
        s.minY=baseMinY; s.maxY=baseMaxY;
    } else {
        const simd_float4 far=-100.f;
        size_t vec=count&~(size_t)3;
        for(size_t i=0;i<vec;i+=4) *(simd_float4 *)(s.depth+i)=far;
        for(size_t i=vec;i<count;i++) s.depth[i]=-100.f;
        memset(s.pixel,0,bytes);
        Scene body=s;
        if(kind==9) chinatsuModel(&body,phase,run,act,headYaw,motion);
        else if(kind) animal(&body,phase,run,act,headYaw,motion,kind);
        else model(&body,phase,run,act,headYaw,motion,reuse);
        bob=body.bob;
        s.minX=body.minX; s.maxX=body.maxX;
        s.minY=body.minY; s.maxY=body.maxY;
        if (reuse) {
            if (base.length!=2*bytes) base=[NSMutableData dataWithLength:2*bytes];
            memcpy(base.mutableBytes,s.depth,bytes);
            memcpy((char *)base.mutableBytes+bytes,s.pixel,bytes);
            bodyAngle=yaw; headAngle=headYaw; baseOutline=gOutlineWidth; baseShadow=gShadowStrength;
            baseMinX=s.minX; baseMaxX=s.maxX;
            baseMinY=s.minY; baseMaxY=s.maxY;
        }
    }
    if (reuse) tigerTail(&s,phase,run,act,motion);
    applyOutlinePass(&s, n, gOutlineWidth);
    drawGroundShadow(s.pixel,n,kind,bob,s.cs,s.sn);
    if (!onMain) free(depth);
    NSImage *image=[[NSImage alloc] initWithSize:NSMakeSize(n,n)];
    [image addRepresentation:rep];
    return image;
}
