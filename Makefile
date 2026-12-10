# DafeiyuPetSmooth — 伴随 hook（com.minis.dafeiyupet 60Hz 显示链快赢验证）
#
# 纯 ObjC runtime，不 swizzle、不依赖 substrate 符号：
#   poll [DFYHost shared]->pet->link，找到 CADisplayLink 后抬到 60Hz，5s 复检。
#
# 只出 arm64e：SpringBoard 是 arm64e 进程，arm64 单切片会被 dyld 静默拒载。
# 本地 clang19 能产 cpusubtype=0x80000002 的 arm64e；但按工作区规则，
# 进系统进程统一走仓库 CI（Apple 官方工具链）构建，本 Makefile 主要供 CI 使用。

export ARCHS = arm64e
export TARGET = iphone:clang:latest:16.0
export INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = DafeiyuPetSmooth
DafeiyuPetSmooth_FILES = DafeiyuPetSmooth.m
DafeiyuPetSmooth_CFLAGS = -fobjc-arc -Wno-deprecated-declarations -Wno-error
DafeiyuPetSmooth_FRAMEWORKS = Foundation UIKit QuartzCore
DafeiyuPetSmooth_LDFLAGS = -Wl,-undefined,dynamic_lookup
DafeiyuPetSmooth_INSTALL_PATH = /Library/MobileSubstrate/DynamicLibraries

include $(THEOS_MAKE_PATH)/tweak.mk

after-install::
	install.exec "killall -9 SpringBoard" || true
