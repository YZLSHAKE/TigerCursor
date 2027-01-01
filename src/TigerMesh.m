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
    float hop=bunny ? run*fmaxf(0,sinf(phase)) : 0;
    float leap=act==26 ? q : 0;
    float load=act==26 ? sinf(fminf(1,q*2.65f)*M_PI) : 0;
    float gallop=fminf(1,fmaxf(0,(run-.69f)*4.6f));
    float sleep=act==15?q:0, stretch=act==18?q:0;
    float sniff=(dog||fox) && act==23?q:0, wash=(!dog&&!fox) && act==23?q:0;
    float play=act==14?q:0, knead=(species==0) && act==19?q:0;
    float rearUp=(panda && act==14) ? q : 0;
    float crouch=stretch*(panda?0:1)+.67*sniff+((species==0||fox)?.56*play:0);
    float jump=bunny?.42*play:dog?.32*play:panda?.18*play:.38*play*fmaxf(0,-cosf(phase));
    float sit=(1-fminf(1,run*1.75f+2*leap))*(1-crouch)*(1-play)*(1-sleep);
    float hip=1.14-.31*sit-.39*sleep+.14*stretch*(panda?0:1)-.12*rearUp;
    float chest=1.29+.09*sit-.52*crouch-.58*sleep-.115*knead+.44*rearUp;
    float bodyWidth=dog?.77f:panda?.76f:bunny?.75f:fox?.64f:.665f;
    s->bob=.035+jump-.22*load+(bunny?.28*hop:run*(dog?.16:.085)*fabsf(sinf(phase)))+.09*gallop*sinf(phase);
    chest+=.11*leap+.07*gallop*cosf(phase);
    hip+=.045*leap-.07*gallop*cosf(phase);
    ball(s,P(0,hip,-.60),bodyWidth,bunny?.78:.72,bunny?.78:.82,fur);
    ball(s,P(0,chest,-.031),bodyWidth*.94,.73,bunny?.76:.846,fur);
    ball(s,P(0,chest-.086,.39),bodyWidth*.72,.632,.466,white);

    // Species-specific tail: curled Shiba plume, lush fox brush, bunny pom-pom, ringed panda tail, or cat tail.
    float sway=motion ? motion->sway.x*.52+motion->angle[2].x*.44 : 0;
    float wag=(act==21?q*sinf(phase*(dog?9:bunny?11:5)):0)+walk*.26+sway;
    if(bunny) {
        V puff=P(.22*wag,hip-.02+.08*hop,-1.34);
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
                // Big fluffy S-curved fox brush with generous white tip.
                v=P(.42*sinf(2.6*u)+.52*bend,hip+.14+.68*sinf(2.1*u)-.18*u,-.92-1.50*u);
            } else if(panda) {
                // Thick, long, horizontally floating ringed tail.
                v=P(.28*sinf(2.2*u)+.45*bend,hip+.08+.24*sinf(2.5*u),-.96-1.44*u);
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
                paw.z+=.42*sit;
                ball(s,base+P(.048*f,-.14,.055),bunny?.38:.332,.47,.456,fur);
            } else {
                paw+=P(.08*f,.02,.66)*stretch*(panda?0:1);
                paw+=P(.28*f,1.25,.55)*rearUp;
                if(panda && act==18) paw+=P(.16*f,.65+.18*f*sinf(phase*4),.74)*q;
                paw+=P(0,.08,-.08)*sleep;
                paw+=P(0,.11*(1+f*sinf(phase*7)),.30+.13*f*cosf(phase*7))*knead;
                if(act==12) paw+=P(.10*f,.58+.09*f*cosf(phase*4),.36)*q;
                if(act==13 && f==-1) paw+=P(.055,dog?.42:.32,dog?.54:.78)*q;
                if(act==16 && f==1) paw+=(dog||fox) ? P(.14,.59,.68)*q : P(.29,.55+.18*sinf(phase*5),.46)*q;
                if(act==19 && (dog||fox||bunny||panda)) paw+=P(.08*f,.19*(1+f*sinf(phase*8)),.43+.24*f*cosf(phase*8))*q;
                if(act==20 && !dog) paw+=P(0,.42+.17*f*sinf(phase*6),.39)*q;
                if(f<0) paw+=P(.115,1.48+.25*sinf(5*phase),.83)*wash;
                paw+=P(.10*f,.26,(dog||fox)?.42:.63)*play*(panda?0:1);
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

    float tilt=act==22?q*(dog||fox?.39:.24):-.206*wash;
    float pitch=.28-.32*crouch-.39*sniff-.24*wash+.16*rearUp;
    float nod=sniff*(.064*cosf(phase*8)-.185)-.097*wash;
    float pant=dog ? .20*(1-sleep)+.24*run+(act==20 ? q*(.54+.22*sinf(phase*9)):0) : 0;
    if(act==20 && dog) pitch+=.10*q;
    float blink=act==17?fminf(1,1.45*q):fminf(1,sleep+wash+.92*knead);
    yaw+=sniff*.21*sinf(phase*4);
    float twitch=q*(.235+.16*sinf(phase*5));
    petHead(s,species,midnight,ginger,caramel,fur,chest+1.035+nod,.35+.28*crouch-.12*rearUp,yaw,pitch,tilt,blink,pant,twitch,
            act==24?-1:act==25?1:0,wash,hop);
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
            float a=(act==19 ? 1 : -1)*phase*2;
            paw+=P(.24*f,.48+.34*f*sinf(a),.42+.30*f*cosf(a))*reach;
        }
        if(act==14) { paw+=P(.42*f,.94,.48)*reach; }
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
    // Zenless Zone Zero — Chinatsu (千夏 / 妄想天使):
    // Pastel mint-green hair + physics high side-ponytail + large teal bow + X-hairclip + pastel pins +
    // mint-gold gradient eyes + white puffy-sleeve idol blouse + choker + teal tie + dark pleated skirt +
    // mini angel wings + asymmetrical white garter sock w/ leg ring + platform shoes.
    enum {
        cMint      = 0x9CE6C4,
        cMintHi    = 0xCCF7E2,
        cMintShade = 0x67BE9A,
        cTealBow   = 0x2FB5A8,
        cTealDark  = 0x1D7872,
        cShirt     = 0xFFFDFB,
        cSkirt     = 0x34384A,
        cSkirtTrim = 0xF0F7F5,
        cPinkAcc   = 0xFF8BB2,
        cBlueAcc   = 0x7BC7FF,
        cChoker    = 0x292634,
        cWing      = 0xF6FBFF,
        cSkin      = 0xFFE6D6
    };
    float swing=run*sinf(phase)*(1+.28f*run), lift=run*fabsf(cosf(phase));
    float reach=act ? sinf(phase) : 0;
    float shy=act==23 ? fminf(1.f,reach*1.65f) : 0;
    float jump=act==14 ? .32f*reach : 0;
    float sit=(act==15) ? fminf(1.f,reach*2.2f) : (act==17 ? fminf(1.f,reach*1.55f) : 0.f);
    float patTap=(act==13) ? reach*reach : 0.f;
    s->bob=lift*.074f+jump-0.54f*sit-0.06f*patTap;

    // Torso: white idol blouse + subtle dark vest contour + black choker + teal necktie
    ball(s,P(0,1.40,0),.47,.50,.32,cShirt);
    ball(s,P(0,1.25,.02),.44,.22,.31,cSkirt);
    // Cute idol collar + black choker + teal necktie with pink pin
    ball(s,P(0,1.72,0),.28,.085,.25,cChoker);
    ball(s,P(0,1.70,.24),.058,.058,.035,cPinkAcc);
    linkPart(s,P(0,1.64,.31),P(0,1.26,.36),.072f,cTealBow);
    ball(s,P(0,1.22,.37),.088,.095,.038,cTealBow);
    ball(s,P(0,1.46,.365),.045,.045,.024,cPinkAcc);

    // Flared dark pleated idol skirt/culottes + white lace hem + waist ribbon
    Ring skirt[]={
        {P(0,1.20,0),.44,.32,cSkirt},
        {P(0,1.04,0),.53,.39,cSkirt},
        {P(0,.90,0),.60,.45,cSkirt},
        {P(0,.84,0),.62,.47,cSkirtTrim}
    };
    sweep(s,skirt,4,P(0,0,1),16);
    // Tiny cute waist bow on front-left
    ball(s,P(-.30,1.16,.32),.095,.065,.05,cPinkAcc);
    ball(s,P(-.20,1.16,.35),.075,.055,.045,cTealBow);

    // Mini Delusion Angel wings on her back — clearly visible past rear hair in 3/4 & back views!
    float wingFlap=0.16f*sinf(phase*3.f)*(run>0.05f || act==14 || act==16 ? 1.f : 0.f)+(act==14 ? .24f*reach : 0.f);
    for (int f=-1;f<=1;f+=2) {
        V wRoot=P(.22f*f,1.26f,-.38f);
        // Upper main wing plume flaring cleanly out and back below rear hair hem
        V wUpMid=P((.74f+.10f*wingFlap)*f,1.44f+.12f*wingFlap,-.80f);
        V wUpTip=P((1.12f+.16f*wingFlap)*f,1.58f+.20f*wingFlap,-1.04f);
        Ring wUpper[]={{wRoot,.09,.075,cWing},{wUpMid,.17,.08,cWing},{wUpTip,.038,.025,cMintHi}};
        sweep(s,wUpper,3,P(0,1,0),10);
        // Middle scalloped feather
        V wMid2=P((.66f+.08f*wingFlap)*f,1.24f+.07f*wingFlap,-.78f);
        V wMidTip=P((.98f+.12f*wingFlap)*f,1.30f+.12f*wingFlap,-.98f);
        Ring wMidWing[]={{wRoot+P(0,-.05,0),.08,.065,cWing},{wMid2,.14,.065,cWing},{wMidTip,.03,.022,cWing}};
        sweep(s,wMidWing,3,P(0,1,0),9);
        // Lower petite feather with pastel tip accent
        V wLow=P((.54f+.06f*wingFlap)*f,1.08f+.04f*wingFlap,-.72f);
        V wLowTip=P((.78f+.08f*wingFlap)*f,1.06f+.06f*wingFlap,-.88f);
        Ring wLower[]={{wRoot+P(0,-.10,0),.07,.055,cWing},{wLow,.11,.052,cWing},{wLowTip,.026,.018,cBlueAcc}};
        sweep(s,wLower,3,P(0,1,0),8);
    }

    // Legs (asymmetrical white garter stocking w/ visible black leg ring on left, fluffy slouchy leg warmer on right) & jointless chibi arms
    for (int sign=-1;sign<=1;sign+=2) {
        float f=sign, step=f*swing, rise=run*MAX(0,f*cosf(phase));
        V hip=P(f*.225,.90,0);
        V standKnee=P(f*.23,.60+.17*rise,.32*step+.09*rise);
        V standFoot=P(f*.23,.245+.26*rise-lift*.074f,.56*step);
        V sitKnee=P(f*.38,.86,.44);
        V sitFoot=P(f*.46,.78,.86);
        V knee=standKnee+(sitKnee-standKnee)*sit;
        V foot=standFoot+(sitFoot-standFoot)*sit;

        if (sign==-1) {
            // Left leg: bare skin upper knee + crisp black garter leg ring clearly below skirt + tall white stocking
            linkPart(s,hip,knee,.158,cSkin);
            V ringA=.18f*hip+.82f*knee, ringB=.02f*hip+.98f*knee;
            linkPart(s,ringA,ringB,.176,cChoker);
            ball(s,.10f*hip+.90f*knee+P(-.06,0,.15),.052,.048,.032,cPinkAcc);
            ball(s,knee+P(0,-.04,0),.152,.145,.150,cShirt);
            linkPart(s,knee+P(0,-.03,0),foot,.138,cShirt);
        } else {
            // Right leg: clearly visible bare skin down to mid-shin + wide fluffy slouchy white leg warmer!
            linkPart(s,hip,knee,.158,cSkin);
            ball(s,knee,.148,.145,.148,cSkin);
            V warmTop=.42f*knee+.58f*foot;
            linkPart(s,knee,warmTop,.130,cSkin);
            Ring warmer[]={
                {warmTop+P(0,.02,0),.162,.162,cShirt},
                {.22f*knee+.78f*foot,.196,.196,cShirt},
                {foot+P(0,.05,0),.212,.212,cSkirtTrim}
            };
            sweep(s,warmer,3,P(0,0,1),12);
        }
        // Platform idol shoes (dark upper + chunky white sole + mint strap)
        ball(s,foot+P(0,0,.066),.198,.192,.272,cChoker);
        ball(s,foot+P(0,-.118,.07),.202,.092,.276,cShirt);
        linkPart(s,foot+P(-.12,.06,.16),foot+P(.12,.06,.16),.026,cTealBow);

        // Jointless cute chibi puffy-sleeve arms
        V shoulder=P(.42*f,1.59,0);
        V paw=P(.64*f,1.06+.25*fabsf(step),.15-.52*step);
        if(act==12) paw=P(.45*f,1.40+.10*f*reach,.86+.12*reach);
        if(act==13) {
            if (sign==-1) {
                // Expressive, anatomically proportional downward-forward pat toward cursor
                V tapPaw=P(-.40f,.84f,.58f);
                paw=paw+(tapPaw-paw)*patTap;
            } else {
                // Subtle balancing lift on opposite hand so click reaction reads crisply
                paw+=P(.06f,.14f,.12f)*patTap;
            }
        }
        if(act==16 && sign==1) paw+=wave(phase);
        if(act==18) paw+=P(.54*f,1.22,.24)*reach;
        if(act==19 || act==20) {
            float a=(act==19 ? 1 : -1)*phase*2;
            paw+=P(.24*f,.48+.34*f*sinf(a),.42+.30*f*cosf(a))*reach;
        }
        if(act==14) paw+=P(.42*f,.94,.46)*reach;
        if(act==23 && sign==-1) paw+=P(.46,.56,.82)*shy;
        if(sit>0.01f) {
            V lapPaw=P(.30*f,1.08,.58);
            paw=paw+(lapPaw-paw)*sit;
        }
        // Puffy white blouse sleeve at shoulder + smooth tapered arm directly to cute hand
        ball(s,shoulder+P(.06*f,-.04,.02),.225,.205,.205,cShirt);
        V cuff=shoulder*0.44f+paw*0.56f;
        linkPart(s,shoulder,cuff,.165f,cShirt);
        linkPart(s,cuff,paw,.112f,cSkin);
        ball(s,cuff,.145,.135,.135,cTealBow); // cute mint/teal sleeve cuff ribbon
        ball(s,paw,.185,.180,.170,cSkin);
    }

    // Switch to head transform so bangs, hairpins, and high side-ponytail turn naturally with headYaw!
    s->cs=cosf(headYaw); s->sn=sinf(headYaw);
    if(act==22) {
        float angle=.31f*reach*(.8f+.2f*sinf(3*phase));
        s->tiltSin=sinf(angle); s->tiltCos=cosf(angle);
    }
    float h=2.54-.09f*shy+.035f*lift-.14f*sit+(act==18?.10f:0.f)*reach-0.11f*patTap;

    // Head base & porcelain face
    ball(s,P(0,h,-.10),1.07,1.03,.94,cMint);
    ball(s,P(0,h-.165,.28),.915,.798,.730,cSkin);

    // Layered mint rear hair + asymmetrical face-framing side locks (smooth uniform pastel mint)
    for(int f=-1;f<=1;f+=2) {
        for(int j=0;j<4;j++) {
            float a=j*.46f, xx=f*cosf(a), zz=-sinf(a);
            V p=P(xx,h,zz);
            float drop=(f<0) ? 0.14f : 0.0f; // slightly asymmetrical longer left framing silhouette
            Ring lock[]={
                {P(xx*.65,h+.64,zz*.68),.02,.02,cMint},
                {p+P(-xx*.09,.16,.03),.31,.31,cMint},
                {p+P(-xx*.08,-.14,0),.33,.34,cMint},
                {p+P(-xx*.09,-.46,-.04),.29,.31,cMint},
                {p+P(-xx*.06,-.74-drop,-.08),.22,.23,cMint},
                {p+P(xx*.16,-.92-drop-.12*swing*f,-.16-.10*lift),.003,.003,cMintHi}
            };
            sweep(s,lock,6,P(0,0,1),10);
        }
        // Soft curved cheek locks framing her face
        float sideExtra=(f<0) ? .16f : 0.f;
        Ring cheek[]={
            {P(.56*f,h+.72,.30),.02,.02,cMint},
            {P(.77*f,h+.34,.50),.23,.25,cMint},
            {P(.84*f,h+.04,.54),.22,.24,cMint},
            {P(.82*f,h-.30,.54),.19,.22,cMint},
            {P(.76*f,h-.58-sideExtra,.58),.13,.15,cMint},
            {P(.60*f,h-.82-sideExtra,.68),.002,.002,cMintHi}
        };
        sweep(s,cheek,6,P(0,0,1),12);

        // Mint-green & gold gradient idol eyes
        float ex=.348f*f;
        if((act==15 && sit>.35f) || act==14 || (act==17 && sit>.35f) || shy>.65f || (act==18 && reach>.45f)) {
            for(int j=0;j<6;j++) {
                float a=j/6.f, b=(j+1)/6.f;
                linkPart(s,cheekPoint(ex-.145+.29*a,-.19+.055*sin(a*M_PI),h,.018),
                         cheekPoint(ex-.145+.29*b,-.19+.055*sin(b*M_PI),h,.018),.027,cChoker);
            }
        } else {
            oval(s,h,ex,-.19,.196,.256,.019,0x21483C);     // dark pine lash/outline
            oval(s,h,ex,-.220,.172,.222,.028,0x55C79B);    // bright mint iris
            oval(s,h,ex,-.156,.106,.152,.036,0x193830);    // deep pupil
            oval(s,h,ex,-.346,.116,.076,.040,0xDAF274);    // bright gold-lime lower crescent
            oval(s,h,ex-.060,-.098,.056,.064,.044,0xFFFFFF); // sparkle highlight
            oval(s,h,ex+.072,-.266,.028,.028,.044,cPinkAcc); // signature tiny pink eye detail
            linkPart(s,cheekPoint(ex+.122*f,-.049,h,.02),cheekPoint(ex+.232*f,.022,h,.015),.025,0x21483C);
        }
        // Soft rosy blush + gentle idol smile
        oval(s,h,.50*f,-.465,.112,.054,.016,cPinkAcc);
        for(int j=0;j<5;j++) {
            float a=j*M_PI/5, b=(j+1)*M_PI/5;
            linkPart(s,P(f*(.055-.055*cos(a)),h-.425-.032*sin(a),.956),
                     P(f*(.055-.055*cos(b)),h-.425-.032*sin(b),.956),.014,0x5E3038);
        }
    }

    // Full straight-cut pastel mint bangs (cohesive soft mint + delicate curved anime gloss arc)
    for(int i=-2;i<=2;i++) {
        float x=i*.255f, z=.955f-.50f*x*x;
        int strand=(i%2) ? 0xA6ECCB : cMint;
        Ring bang[]={
            {P(.16*x,h+1.04,-.02),.04,.05,cMint},
            {P(.58*x,h+.90,.44),.185,.20,cMint},
            {P(.88*x,h+.62,z-.21),.205,.195,cMint},
            {P(x,h+.44,z-.07),.188,.148,strand},
            {P(x,h+.28,z-.015),.168,.110,strand},
            {P(x+.028,h+.10+.02*(i%2),z+.032),.142,.075,strand},
            {P(x+.052,h+.01+.03*(i%2),z+.034),.001,.001,cMint}
        };
        sweep(s,bang,7,P(0,0,1),12);
    }
    // Delicate thin curved anime hair sheen floating cleanly across her forehead bangs
    for(int j=-3;j<3;j++) {
        float x0=j*.17f, x1=(j+1)*.17f;
        float z0=1.048f-.50f*x0*x0, z1=1.048f-.50f*x1*x1;
        float y0=h+.36f-.06f*x0*x0, y1=h+.36f-.06f*x1*x1;
        linkPart(s,P(x0,y0,z0),P(x1,y1,z1),.028f,cMintHi);
    }

    // Signature Hairpins cleanly seated ON the front surface of her bangs!
    float clipJitter=(act==24 || act==25) ? .06f*reach*sinf(phase*5.f) : 0.f;
    // Left Black X-shaped hairclip (proud of bangs surface z ~ 0.96)
    V xc=P(-.50f,h+.29f+clipJitter,.98f);
    linkPart(s,xc+P(-.125f,-.095f,.015f),xc+P(.125f,.095f,.055f),.036f,cChoker);
    linkPart(s,xc+P(-.125f,.095f,.015f),xc+P(.125f,-.095f,.055f),.036f,cChoker);
    // Right Pastel pink & sky-blue parallel barrettes cleanly on front-right bangs
    linkPart(s,P(.36f,h+.37f+clipJitter,1.03f),P(.66f,h+.30f+clipJitter,.89f),.038f,cPinkAcc);
    linkPart(s,P(.39f,h+.23f+clipJitter,1.02f),P(.69f,h+.17f+clipJitter,.87f),.036f,cBlueAcc);

    // ICONIC HIGH SIDE-PONYTAIL + BIG TEAL BOW (Physics-driven spring swing, tucked neatly inside canvas!)
    float wag=(act==21) ? sinf(phase) : 0.f;
    float bowBounce=(act==25) ? .22f*reach*sinf(phase*5.f) : 0.f;
    V tieRoot=P(.68f,h+.60f,-.24f);

    // Prominent sculpted teal ribbon bow at the high side-ponytail root
    for (int f=-1;f<=1;f+=2) {
        V loopDir=P(.26f*f+.14f,.38f+bowBounce+.10f*f,-.14f);
        Ring bowLoop[]={
            {tieRoot,.06,.055,cTealDark},
            {tieRoot+loopDir*.48f,.22,.13,cTealBow},
            {tieRoot+loopDir*.86f,.25,.13,cTealBow},
            {tieRoot+loopDir*1.04f,.03,.03,0x55D4C8}
        };
        sweep(s,bowLoop,4,P(0,0,1),12);
        // Cute flowing ribbon tails hanging cleanly behind/below the bow
        V rMid=tieRoot+P(.10f+.11f*f,-.32f,-.16f);
        V rEnd=tieRoot+P(.16f+.20f*f+0.09f*wag*sinf(4*phase),-.66f,-.26f);
        Ring rib[]={
            {tieRoot,.05,.035,cTealDark},
            {rMid,.095,.036,cTealBow},
            {rEnd,.11,.028,cTealBow},
            {rEnd+P(.04f*f,-.11f,-.02f),.003,.003,0x55D4C8}
        };
        sweep(s,rib,4,P(0,0,1),8);
    }
    ball(s,tieRoot+P(.04f,.02f,.06f),.14,.13,.11,0x55D4C8);

    // Lush uniform pastel-mint high side-ponytail cascading softly downward beside her shoulder!
    static const float ponyR[]={.15,.23,.29,.31,.31,.30,.28,.26,.24,.22,.20,.18,.15,.12,.08,.004};
    Ring pony[16], ponySub[12];
    V pp=tieRoot+P(.08f,.05f,-.06f);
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
            float swayX=fminf(1.0f,fmaxf(-1.0f,0.38f*idle+0.65f*waveSw+0.48f*bend.x));
            // Compact graceful outward arch near root, then smooth wavy downward drape (never clips canvas!)
            float archOut=(t<0.28f) ? (0.115f*(1.f-t/0.28f)) : 0.008f;
            float dx=archOut+0.045f*sinf(t*6.0f)+0.055f*swayX;
            float dy=(t<0.16f ? (0.05f-0.36f*t) : -0.155f)+0.035f*fabsf(bend.y)+(act==14 ? .045f*reach : 0.f);
            float dz=(-0.052f-0.032f*cosf(t*5.5f)+0.04f*bend.y);
            pp+=P(dx,dy,dz);
        }
        // Soft uniform pastel mint throughout (gentle highlight on top crest & pale tip — NO dark stripes!)
        int col=(i>=2 && i<=4) ? 0xB3F0D4 : (i>=13 ? cMintHi : cMint);
        pony[i]=(Ring){pp,ponyR[i],ponyR[i]*.92f,col};
        if (i<12) {
            float st=i/11.f;
            V sp=pp+P(-.12f+.05f*sinf(st*5.f),-.05f,-.12f-.05f*st);
            float sr=ponyR[i+2]*0.68f*(1.f-0.25f*st);
            if (i==11) sr=0.004f;
            ponySub[i]=(Ring){sp,sr,sr*.90f,(i>=9 ? cMintHi : cMint)};
        }
    }
    sweep(s,pony,16,P(0,0,1),14);
    sweep(s,ponySub,12,P(0,0,1),10);

    // Cute tiny ahoge curl on top of her head
    Ring ahoge[]={
        {P(-.05,h+.95,-.02),.032,.036,cMintShade},
        {P(-.18,h+1.16,-.02),.062,.060,cMint},
        {P(-.08,h+1.32,-.02),.068,.066,cMintHi},
        {P(.10,h+1.30,-.02),.035,.038,cMintHi},
        {P(.18,h+1.20,-.02),.002,.002,cMint}
    };
    sweep(s,ahoge,5,P(0,0,1),9);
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
