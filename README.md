# DafeiyuPetSmooth — 大肥鱼桌宠 60Hz（伴随 hook）

给 `com.minis.dafeiyupet`（Minis 大肥鱼桌宠 1.7.2）的显示链抬频，验证拖拽/甩抛跟手度。

## 现状问题（两变量，本包只动其一）

- **① 显示链 30Hz**：`-[DFYPetView initWithFrame:]` 里 `setPreferredFramesPerSecond:30` 写死（`decompiled.c:41060`），拖拽位置更新 / 帧切换被量化到 30Hz。
- **② 素材 12fps**：上游转换器 `fps=12` 丢帧，快速动作 12 张/秒（本包**不动**，后续单独重转）。

本包只做①（把显示链抬到 60Hz 封顶），消除 12fps 帧的不均匀量化抖动；兼容基础机型，不再冲 120。

## 原理

- 纯 ObjC runtime，不 swizzle、无 block、无自有类。
- `[DFYHost shared]->pet->link` 拿到 `CADisplayLink` → `setPreferredFramesPerSecond:60`。
- 每 5s 复检，pet 视图重建后自动再抬。
- 成功自证：`/var/mobile/Library/Preferences/.dafeiyupetsmooth.status` 写 `applied: display link -> 60 Hz (capped)`，并打一条 NSLog。

## 构建

走仓库 CI（Apple 官方工具链，产真 arm64e）。本地语法自检可用 WSL tc19：
```bash
wsl -e bash -lc 'cd /mnt/d/WorkBudy/iOS-Tweaks/DafeiyuPetSmooth && \
  export THEOS=~/theos && \
  ~/tc19/linux/iphone/bin/clang -fsyntax-only -fobjc-arc \
    -isysroot ~/tc19/SDK/iphoneos -target arm64e-apple-ios16.0 \
    DafeiyuPetSmooth.m'
```

## 实机验证

1. 装本包 + 原包，respring。
2. `cat /var/mobile/Library/Preferences/.dafeiyupetsmooth.status` 应见 `applied: display link -> 60 Hz (capped)`。
3. 拖拽/甩抛/待机看是否更跟手；对比装前装后。
4. 判定：若明显改善 → 主因是 30Hz 量化，后续上 30fps 素材；若改善有限 → 主因是 12fps 素材，转 Phase A 重转。

## 还原依据

`analysis/minis-dafeiyupet-172/REPORT.md` §5/§6、`work/decompiled.c:41060`、`work/objc_methods.txt`。
