/* 演示用的偏移表
 *
 * 真实游戏里这些值是游戏版本决定的（GWorld 那套）。
 * 演示 App 里由 fake.c 按这套值自己搭一块假内存，所以随便取，只要前后自洽。
 */
#ifndef GAME_OFFSETS_H
#define GAME_OFFSETS_H

#define ESP_MODULE_NAME  "DemoGame"

#define OFF_GWORLD            0x1000   /* UWorld** */
#define OFF_PERSISTENTLEVEL   0x0010   /* UWorld -> ULevel* */
#define OFF_ACTORS            0x0020   /* ULevel -> TArray<AActor*> */
#define OFF_ROOTCOMPONENT     0x0030   /* AActor -> USceneComponent* */
#define OFF_RELATIVELOC       0x0040   /* USceneComponent -> FVector */
#define OFF_TEAMID            0x0038
#define OFF_BHEALTH           0x003c
#define OFF_BISDEAD           0x0034

#define OFF_LOCALPLAYERS      0x0018
#define OFF_PLAYERCONTROLLER  0x0008
#define OFF_CAMERAMANAGER     0x0008
#define OFF_CAMERACACHE       0x0010
#define OFF_CAM_LOC           0x0000
#define OFF_CAM_ROT           0x000c
#define OFF_CAM_FOV           0x0018

#endif
