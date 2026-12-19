export THEOS ?= $(HOME)/theos
THEOS_PACKAGE_SCHEME = rootless

TARGET := iphone:clang:16.5:15.0
ARCHS := arm64

INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = Anim26

Anim26_FILES = \
	src/Tweak.x \
	src/Anim26Config.m \
	src/Anim26PositionClassifier.m \
	src/Anim26TransitionAnalyzer.m \
	src/Anim26DeformationGeometry.m \
	src/Anim26LayerState.m \
	src/Anim26OpeningAnimator.m \
	src/Anim26ClosingAnimator.m

Anim26_FRAMEWORKS = UIKit QuartzCore CoreGraphics Foundation
Anim26_CFLAGS = -fobjc-arc -Isrc -Wall -Wextra -Werror=implicit-function-declaration

include $(THEOS_MAKE_PATH)/tweak.mk
SUBPROJECTS += anim26prefs
include $(THEOS_MAKE_PATH)/aggregate.mk
