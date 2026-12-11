#ifndef MEM_H
#define MEM_H
#include <stdint.h>
#include <stddef.h>

#ifdef __OBJC__
#import <UIKit/UIKit.h>
#endif

#ifdef __cplusplus
extern "C" {
#endif

uintptr_t module_base(void);
int       rd(uint64_t addr, void *out, size_t size);
uint64_t  rp(uint64_t addr);
float     rf(uint64_t addr);
int32_t   ri(uint64_t addr);

#ifdef __OBJC__
UIView *ESPOverlayCreate(CGRect frame);
void    ESP_SetEnabled(int on);
void    ESP_SetMaxDist(int meters);
int     ESP_IsReady(void);
#endif

#ifdef __cplusplus
}
#endif
#endif
