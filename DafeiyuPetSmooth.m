//
//  DafeiyuPetSmooth.m — 伴随 hook（com.minis.dafeiyupet 120Hz 显示链快赢验证）
//
//  目标：把 DafeiyuPet 的 CADisplayLink 从 30Hz 抬到 120Hz（ProMotion），
//        验证拖拽/甩抛跟手度与动画节奏改善（只改显示链这一个变量，不动素材）。
//  实测：60Hz 下动画抖动消失但拖拽仍不如系统（系统图标拖拽跑 120Hz）；
//        抬到 120 对齐 ProMotion，跟手度才能逼近系统。
//
//  方法：纯 ObjC runtime，不 swizzle、不依赖 substrate 符号、无块、无自有类。
//        poll [DFYHost shared]->pet->link 拿到 CADisplayLink，
//        setPreferredFramesPerSecond:120，之后每 5s 复检一次（防 pet 视图重建后回落）。
//
//  还原依据（analysis/minis-dafeiyupet-172/work/decompiled.c）：
//    -[DFYPetView initWithFrame:] @0x041f9c 内
//      objc_stub::setPreferredFramesPerSecond_(link, …, 0x1e /*30Hz*/)  —— decompiled.c:41060
//    -[DFYHost shared]   @0x0359c4   （类方法，返回单例）
//    -[DFYHost pet]      @0x03cb3c   （返回 DFYPetView 实例）
//    -[DFYPetView link]  @0x048b98   （返回 CADisplayLink）
//
//  自证：成功抬频后写 /var/mobile/Library/Preferences/.dafeiyupetsmooth.status
//        并打一条 NSLog；找不到 DFYHost/link 时静默 1s 重试（不刷日志）。

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>

#define kTargetFPS 120
#define kStatusPath @"/var/mobile/Library/Preferences/.dafeiyupetsmooth.status"

static BOOL dsm_applied_once = NO;

static void dsm_status(NSString *s) {
    [s writeToFile:kStatusPath atomically:YES encoding:NSUTF8StringEncoding error:NULL];
    NSLog(@"[DafeiyuPetSmooth] %@", s);
}

static void dsm_apply(void);

static void dsm_schedule(double delay) {
    // dispatch_after_f：用函数指针，不用 block，规避 arm64e 的 block isa PAC 代码生成。
    dispatch_after_f(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)),
                     dispatch_get_main_queue(), NULL, (dispatch_function_t)dsm_apply);
}

static void dsm_apply(void) {
    Class hostCls = objc_getClass("DFYHost");
    id host = hostCls ? ((id (*)(id, SEL))objc_msgSend)((id)hostCls, sel_registerName("shared")) : nil;
    id pet  = host    ? ((id (*)(id, SEL))objc_msgSend)(host, sel_registerName("pet"))  : nil;
    CADisplayLink *link = pet ? (CADisplayLink *)((id (*)(id, SEL))objc_msgSend)(pet, sel_registerName("link")) : nil;

    if (!link) {
        // DFYHost / pet 启动晚于本层，1s 后重试（不落盘，避免刷日志）。
        dsm_schedule(1.0);
        return;
    }

    // ProMotion 解锁：旧接口 setPreferredFramesPerSecond:120 在 120Hz 屏上被系统封顶 60，
    // 必须用 preferredFrameRateRange（iOS 15+）才能真正跑到 120。
    CAFrameRateRange range  = CAFrameRateRangeMake(1.0f, (float)kTargetFPS, (float)kTargetFPS);
    CAFrameRateRange before = link.preferredFrameRateRange;

    if (before.maximum < (float)kTargetFPS) {
        link.preferredFrameRateRange = range;         // 主：解锁 ProMotion 到 120
        link.preferredFramesPerSecond = kTargetFPS;   // 副：非 ProMotion 兜底（本机无效但无害）
        if (!dsm_applied_once) {
            dsm_applied_once = YES;
            dsm_status([NSString stringWithFormat:
                @"applied: preferredFrameRateRange max %.0f -> %d Hz",
                before.maximum, (int)kTargetFPS]);
        }
    }

    // 复检：pet 视图/显示链被重建（换肤/重进）后重新抬到 120。
    dsm_schedule(5.0);
}

__attribute__((constructor))
static void dsm_init(void) {
    dsm_status(@"loaded: waiting for DFYHost");
    dsm_schedule(0.5);
}
