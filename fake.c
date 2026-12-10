/* 假数据源：在一块自己分配的字节数组里搭一个"像 UE4 的内存布局"
 *
 * esp.mm 一行都不用改 —— 它调 module_base() / rp() / rf() / ri()，
 * 这里把同样四个函数实现成读这块假内存。真机上换成 remote.c
 * （内核页表读）就是真游戏数据，接口完全一致。
 *
 * 布局（地址都是绝对地址，rp() 读出来就是指针）：
 *
 *   base+0x1000  8字节   -> UWorld*            (OFF_GWORLD)
 *   base+0x2000  UWorld
 *        +0x10 -> ULevel*          (OFF_PERSISTENTLEVEL)
 *        +0x18 -> ULocalPlayer*[]  (OFF_LOCALPLAYERS)
 *   base+0x3000  ULevel
 *        +0x20 -> AActor*[]        (OFF_ACTORS)
 *        +0x28    count
 *   base+0x5000  AActor*[N]
 *   base+0x6000+i*0x100  AActor
 *        +0x30 -> USceneComponent*
 *        +0x34    bDead (int32)
 *        +0x38    TeamID (int32)
 *        +0x3c    Health (float)
 *        +0x80 是 USceneComponent，+0x40 -> FVector(float x,y,z)
 *   base+0x4000  ULocalPlayer*[1] -> base+0x4300
 *   base+0x4300  ULocalPlayer  +0x08 -> APlayerController*
 *   base+0x4400  APlayerController +0x08 -> APlayerCameraManager*
 *   base+0x4500  APlayerCameraManager +0x10 -> FCameraCacheEntry
 *   base+0x4510  POV: +0x00 loc(3f) +0x0c rot(3f) +0x18 fov(1f)
 */
#include "mem.h"
#include "game_offsets.h"
#include <string.h>
#include <math.h>
#include <time.h>

#define MEM_SIZE   0x40000
#define ACTOR_MAX  24

static uint8_t  g_mem[MEM_SIZE] __attribute__((aligned(0x4000)));
static int      g_init = 0;
static double   g_lastTick = 0;
static double   g_angle = 0;

/* 菜单可调的项 */
int   demo_enabled   = 1;
int   demo_team_only = 0;
float demo_max_dist  = 400.f;   /* 米 */

static inline uint8_t *A(uint64_t off) { return g_mem + off; }
static inline void putptr(uint64_t at, uint64_t val) { memcpy(A(at), &val, 8); }

static uint64_t B(void) { return (uint64_t)(uintptr_t)g_mem; }

static void build(void) {
    if (g_init) return;
    memset(g_mem, 0, sizeof(g_mem));
    const uint64_t base = B();

    /* --- 相机链 --- */
    putptr(0x4000, base + 0x4300);                 /* LocalPlayers[0] */
    putptr(0x4300 + OFF_PLAYERCONTROLLER, base + 0x4400);
    putptr(0x4400 + OFF_CAMERAMANAGER,    base + 0x4500);
    putptr(0x4500 + OFF_CAMERACACHE,      base + 0x4510);

    /* --- 世界 --- */
    putptr(OFF_GWORLD, base + 0x2000);             /* gWorld 槽 */
    putptr(0x2000 + OFF_PERSISTENTLEVEL, base + 0x3000);
    putptr(0x2000 + OFF_LOCALPLAYERS,    base + 0x4000);

    /* --- 关卡 / 实体 --- */
    putptr(0x3000 + OFF_ACTORS, base + 0x5000);
    int32_t n = ACTOR_MAX;
    memcpy(A(0x3000 + OFF_ACTORS + 8), &n, 4);
    int32_t cap = ACTOR_MAX;
    memcpy(A(0x3000 + OFF_ACTORS + 12), &cap, 4);

    for (int i = 0; i < ACTOR_MAX; i++) {
        uint64_t actor = 0x6000 + (uint64_t)i * 0x100;
        putptr(0x5000 + (uint64_t)i * 8, base + actor);
        putptr(actor + OFF_ROOTCOMPONENT, base + actor + 0x80);

        int32_t dead = 0;
        memcpy(A(actor + OFF_BISDEAD), &dead, 4);

        int32_t team = (i % 2 == 0) ? 0 : 1;
        memcpy(A(actor + OFF_TEAMID), &team, 4);

        float hp = 100.f - (float)(i * 3);
        memcpy(A(actor + OFF_BHEALTH), &hp, 4);
    }
    g_init = 1;
}

/* 每 1/60 秒推进一次动画 */
static void tick(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    double now = (double)ts.tv_sec + (double)ts.tv_nsec / 1e9;
    if (now - g_lastTick < 0.016) return;
    g_lastTick = now;
    g_angle += 0.012;

    /* 相机：原地缓慢左右看 */
    float yaw = (float)(sin(g_angle * 0.7) * 45.0);
    struct { float x, y, z; } loc = { 0.f, 0.f, 150.f };
    struct { float p, y, r; } rot = { -5.f, yaw, 0.f };
    float fov = 90.f;
    memcpy(A(0x4510 + OFF_CAM_LOC), &loc, 12);
    memcpy(A(0x4510 + OFF_CAM_ROT), &rot, 12);
    memcpy(A(0x4510 + OFF_CAM_FOV), &fov, 4);

    /* 实体：围成一圈慢慢转，远近不同 */
    for (int i = 0; i < ACTOR_MAX; i++) {
        uint64_t comp = 0x6000 + (uint64_t)i * 0x100 + 0x80;
        float a = (float)(g_angle * 0.6 + i * (6.2831853f / ACTOR_MAX));
        float r = 280.f + (float)(i % 5) * 130.f;
        float p[3] = { r * cosf(a), r * sinf(a), 0.f };
        memcpy(A(comp + OFF_RELATIVELOC), p, 12);

        /* 一半在跑动（血量变化），用来验证血条 */
        uint64_t actor = 0x6000 + (uint64_t)i * 0x100;
        float hp = 55.f + 45.f * (float)fabs(sin(g_angle * 1.3 + i));
        memcpy(A(actor + OFF_BHEALTH), &hp, 4);
    }
}

/* ---------------- 给 esp.mm 的四个接口 ---------------- */
uintptr_t module_base(void) { build(); return (uintptr_t)g_mem; }

int rd(uint64_t addr, void *out, size_t size) {
    build();
    tick();
    uint64_t base = B();
    if (addr < base || addr + size > base + MEM_SIZE) return 0;
    memcpy(out, (void *)(uintptr_t)addr, size);
    return 1;
}

uint64_t rp(uint64_t a) { uint64_t v = 0; return rd(a, &v, 8) ? v : 0; }
float    rf(uint64_t a) { float v = 0.f;  return rd(a, &v, 4) ? v : 0.f; }
int32_t  ri(uint64_t a) { int32_t v = 0;  return rd(a, &v, 4) ? v : 0; }
