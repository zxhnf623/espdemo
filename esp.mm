#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#include <math.h>
#include "game_offsets.h"
#include "mem.h"

typedef struct { float x, y, z; } FVec;
typedef struct { float pitch, yaw, roll; } FRot;

struct CamState {
    FVec loc; FRot rot; float fov; int ok;
    float vx, vy, vz;            /* 前向 */
    float rx, ry, rz;            /* 右向 */
    float ux, uy, uz;            /* 上向  */
};

static CamState g_cam;
static CGSize   g_screen = {0, 0};
static int      g_enabled = 1;
static int      g_maxDist = 400;

static inline float deg2rad(float d) { return d * (float)M_PI / 180.f; }

/* ---------------- 相机 ---------------- */
static void ReadCamera(void) {
    g_cam.ok = 0;
    uintptr_t b = module_base();
    if (!b) return;

    uint64_t world = rp(b + OFF_GWORLD);
    if (!world) return;

    uint64_t lpArr = rp(world + OFF_LOCALPLAYERS);
    if (!lpArr) return;
    uint64_t lp = rp(lpArr);
    if (!lp) return;

    uint64_t pc = rp(lp + OFF_PLAYERCONTROLLER);
    if (!pc) return;
    uint64_t mgr = rp(pc + OFF_CAMERAMANAGER);
    if (!mgr) return;

    uint64_t cache = mgr + OFF_CAMERACACHE;
    if (!rd(cache + OFF_CAM_LOC, &g_cam.loc, 12)) return;
    if (!rd(cache + OFF_CAM_ROT, &g_cam.rot, 12)) return;
    g_cam.fov = rf(cache + OFF_CAM_FOV);
    if (g_cam.fov < 1.f || g_cam.fov > 179.f) g_cam.fov = 90.f;

    float yaw = deg2rad(g_cam.rot.yaw);
    float pit = deg2rad(g_cam.rot.pitch);
    float rol = deg2rad(g_cam.rot.roll);

    /* UE4: Z-up, X-forward, Y-right。FRotator 单位是度 */
    float cy = cosf(yaw), sy = sinf(yaw);
    float cp = cosf(pit), sp = sinf(pit);
    float cr = cosf(rol), sr = sinf(rol);

    g_cam.vx =  cp * cy;
    g_cam.vy =  cp * sy;
    g_cam.vz =  sp;

    /* 右向 = 前向 × up(0,0,1) 归一化 */
    g_cam.rx =  sy;
    g_cam.ry = -cy;
    g_cam.rz =  0.f;

    /* 上向 = 右向 × 前向（叉积） */
    g_cam.ux = g_cam.ry * g_cam.vz - g_cam.rz * g_cam.vy;
    g_cam.uy = g_cam.rz * g_cam.vx - g_cam.rx * g_cam.vz;
    g_cam.uz = g_cam.rx * g_cam.vy - g_cam.ry * g_cam.vx;

    /* roll：绕前向轴旋转上/右向量 */
    if (fabsf(rol) > 0.0001f) {
        float cr2 = cr, sr2 = sr;
        float rx2 = g_cam.rx * cr2 + g_cam.ux * sr2;
        float ry2 = g_cam.ry * cr2 + g_cam.uy * sr2;
        float rz2 = g_cam.rz * cr2 + g_cam.uz * sr2;
        float ux2 = g_cam.ux * cr2 - g_cam.rx * sr2;
        float uy2 = g_cam.uy * cr2 - g_cam.ry * sr2;
        float uz2 = g_cam.uz * cr2 - g_cam.rz * sr2;
        g_cam.rx = rx2; g_cam.ry = ry2; g_cam.rz = rz2;
        g_cam.ux = ux2; g_cam.uy = uy2; g_cam.uz = uz2;
    }

    g_cam.ok = 1;
}

/* ---------------- WorldToScreen ---------------- */
static bool WorldToScreen(FVec w, CGPoint *out) {
    if (!g_cam.ok) return false;
    float dx = w.x - g_cam.loc.x;
    float dy = w.y - g_cam.loc.y;
    float dz = w.z - g_cam.loc.z;

    float cx = dx * g_cam.vx + dy * g_cam.vy + dz * g_cam.vz;   /* 深度 */
    float sx = dx * g_cam.rx + dy * g_cam.ry + dz * g_cam.rz;   /* 右   */
    float sy = dx * g_cam.ux + dy * g_cam.uy + dz * g_cam.uz;   /* 上   */

    if (cx < 10.f) return false;

    float halfH = tanf(deg2rad(g_cam.fov) * 0.5f);
    float aspect = (float)(g_screen.width / g_screen.height);
    float halfV = halfH / (aspect > 0.01f ? aspect : 1.f);

    out->x = g_screen.width  * 0.5f + (sx / cx) / halfH * (g_screen.width  * 0.5f);
    out->y = g_screen.height * 0.5f - (sy / cx) / halfV * (g_screen.height * 0.5f);
    return true;
}

/* ---------------- 覆盖层 ---------------- */
@interface ESPView : UIView
@property (nonatomic, strong) CADisplayLink *link;
@end

@implementation ESPView

- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.backgroundColor = UIColor.clearColor;
        self.opaque = NO;
        self.userInteractionEnabled = NO;
        self.link = [CADisplayLink displayLinkWithTarget:self selector:@selector(tick)];
        self.link.preferredFramesPerSecond = 30;
        [self.link addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
    }
    return self;
}

- (void)tick { if (g_enabled) [self setNeedsDisplay]; }

- (void)drawRect:(CGRect)rect {
    g_screen = rect.size;
    ReadCamera();
    if (!g_cam.ok) return;

    uintptr_t b = module_base();
    uint64_t world = rp(b + OFF_GWORLD);
    if (!world) return;
    uint64_t level = rp(world + OFF_PERSISTENTLEVEL);
    if (!level) return;

    uint64_t actors = rp(level + OFF_ACTORS);
    int32_t  count  = ri(level + OFF_ACTORS + 8);
    if (!actors || count <= 0 || count > 20000) return;

    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGContextSetLineWidth(ctx, 1.4f);

    for (int32_t i = 0; i < count; i++) {
        uint64_t actor = rp(actors + (uint64_t)i * 8);
        if (!actor) continue;

        /* 过滤：死亡 / 血量 / 队伍 */
        if (OFF_BISDEAD && ri(actor + OFF_BISDEAD)) continue;
        float hp = OFF_BHEALTH ? rf(actor + OFF_BHEALTH) : 100.f;
        if (hp <= 0.f || hp > 500.f) continue;

        int32_t team = OFF_TEAMID ? ri(actor + OFF_TEAMID) : -1;

        uint64_t root = rp(actor + OFF_ROOTCOMPONENT);
        if (!root) continue;

        FVec wp;
        if (!rd(root + OFF_RELATIVELOC, &wp, 12)) continue;

        float dist = sqrtf((wp.x - g_cam.loc.x) * (wp.x - g_cam.loc.x) +
                           (wp.y - g_cam.loc.y) * (wp.y - g_cam.loc.y) +
                           (wp.z - g_cam.loc.z) * (wp.z - g_cam.loc.z)) / 100.f;
        if (dist > g_maxDist || dist < 0.5f) continue;

        FVec head = { wp.x, wp.y, wp.z + 88.f };
        FVec foot = { wp.x, wp.y, wp.z - 2.f  };

        CGPoint sh, sf;
        if (!WorldToScreen(head, &sh)) continue;
        if (!WorldToScreen(foot, &sf)) { sf = sh; sh.y -= 40.f; }

        float h = sf.y - sh.y;
        if (h < 5.f || h > rect.size.height * 1.5f) continue;
        float w = h * 0.42f;
        CGRect box = CGRectMake(sh.x - w * 0.5f, sh.y, w, h);

        UIColor *c = (team == 0) ? UIColor.redColor
                    : (team == 1) ? UIColor.greenColor
                                  : UIColor.yellowColor;
        CGContextSetStrokeColorWithColor(ctx, c.CGColor);
        CGContextStrokeRect(ctx, box);

        /* 血条 */
        if (OFF_BHEALTH) {
            float r = fminf(hp / 100.f, 1.f);
            CGContextSetFillColorWithColor(ctx, c.CGColor);
            CGContextFillRect(ctx, CGRectMake(box.origin.x - 4.5f, box.origin.y + h * (1.f - r), 2.5f, h * r));
        }

        /* 距离 */
        NSString *t = [NSString stringWithFormat:@"%.0fm", dist];
        [t drawAtPoint:CGPointMake(box.origin.x, box.origin.y - 13.f)
        withAttributes:@{ NSFontAttributeName: [UIFont boldSystemFontOfSize:9],
                          NSForegroundColorAttributeName: c }];

        /* 中心射线 */
        CGContextMoveToPoint(ctx, rect.size.width * 0.5f, rect.size.height * 0.5f);
        CGContextAddLineToPoint(ctx, sh.x, sh.y);
        CGContextStrokePath(ctx);
    }
}

- (void)dealloc { [self.link invalidate]; }
@end

/* 供 Tweak 调用 */
UIView *ESPOverlayCreate(CGRect frame) {
    return [[ESPView alloc] initWithFrame:frame];
}

/* ---- 给设置界面用的开关 ---- */
void ESP_SetEnabled(int on)   { g_enabled = on ? 1 : 0; }
void ESP_SetMaxDist(int meters) { if (meters > 10 && meters < 2000) g_maxDist = meters; }
int  ESP_IsReady(void)        { return g_cam.ok; }
