TARGET = iphone:clang:3.1.3:3.0
ARCHS = armv6 armv7
PACKAGE_FORMAT = ipa

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = notPipe
notPipe_FILES = main.m NPAppDelegate.m NPJSON.m NPAPIClient.m NPAsyncImageView.m NPVideoListCell.m NPCommentCell.m NPHomeController.m NPVideoController.m NPChannelController.m NPLoginController.m NPSettingsController.m
notPipe_FRAMEWORKS = UIKit Foundation MediaPlayer QuartzCore
notPipe_CFLAGS = -fno-objc-arc -Wno-deprecated-declarations
notPipe_USE_MODULES = 0
notPipe_INSTALL_PATH = /Applications
notPipe_RESOURCE_FILES = Resources/Info.plist

include $(THEOS_MAKE_PATH)/application.mk
