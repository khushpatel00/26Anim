export TARGET ?= iphone:clang:16.5:15.0
export ARCHS ?= arm64
THEOS_PACKAGE_SCHEME ?= rootless

include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = Anim26Prefs
Anim26Prefs_FILES = Anim26RootListController.m ../src/Anim26Config.m
Anim26Prefs_FRAMEWORKS = UIKit Foundation CoreGraphics
Anim26Prefs_PRIVATE_FRAMEWORKS = Preferences
Anim26Prefs_INSTALL_PATH = /Library/PreferenceBundles
Anim26Prefs_CFLAGS = -fobjc-arc -I../src -Wall -Wextra

include $(THEOS_MAKE_PATH)/bundle.mk
