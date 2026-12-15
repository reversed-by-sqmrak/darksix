CC ?= cc
CFLAGS ?= -std=c99 -Wall -Wextra -Werror -O2

DARKOS6_THEOS ?= $(THEOS)
DARKOS6_SDK ?= $(DARKOS6_THEOS)/sdks/iPhoneOS6.1.sdk
DARKOS6_CLANG ?= $(DARKOS6_THEOS)/toolchain/linux/iphone/bin/clang
DARKOS6_LDID ?= $(DARKOS6_THEOS)/toolchain/linux/iphone/bin/ldid
DARKOS6_PYTHON ?= python3
DARKOS6_VERSION ?= 1.0.1

IOS_FLAGS = -target armv7-apple-ios6.0 -isysroot "$(DARKOS6_SDK)" -fno-objc-arc -fblocks \
            -Wall -Wextra -Wno-unused-parameter -Iapp -Icore \
            -I"$(DARKOS6_THEOS)/vendor/include" -F"$(DARKOS6_THEOS)/vendor/lib"

TWEAK_SRC = $(wildcard app/*.m) core/darkos6_schedule.c
PREFS_SRC = $(wildcard prefs/*.m)

.PHONY: test check clean deb stage

test: build/test_schedule
	./build/test_schedule

# compares the source hook tables with the table extracted from the original package
check: test
	$(DARKOS6_PYTHON) scripts/check_hooks.py

build/test_schedule: core/darkos6_schedule.c core/darkos6_schedule.h tests/test_schedule.c
	mkdir -p build
	$(CC) $(CFLAGS) -Icore core/darkos6_schedule.c tests/test_schedule.c -o $@

clean:
	rm -rf build

build/DarkOS6.dylib: $(TWEAK_SRC) $(wildcard app/*.h) $(wildcard core/*.h)
	@test -x "$(DARKOS6_CLANG)" || { echo 'set DARKOS6_THEOS or DARKOS6_CLANG' >&2; exit 1; }
	@test -d "$(DARKOS6_SDK)" || { echo 'set DARKOS6_SDK to an iOS 6 SDK' >&2; exit 1; }
	mkdir -p build
	$(DARKOS6_CLANG) $(IOS_FLAGS) -dynamiclib $(TWEAK_SRC) \
		-framework UIKit -framework Foundation -framework CoreFoundation \
		-framework CoreGraphics -framework QuartzCore \
		-L"$(DARKOS6_THEOS)/vendor/lib" -lsubstrate \
		-o $@
	"$(DARKOS6_LDID)" -S $@

build/DarkOS6Prefs: $(PREFS_SRC) $(wildcard prefs/*.h)
	@test -x "$(DARKOS6_CLANG)" || { echo 'set DARKOS6_THEOS or DARKOS6_CLANG' >&2; exit 1; }
	mkdir -p build
	$(DARKOS6_CLANG) $(IOS_FLAGS) -bundle $(PREFS_SRC) \
		-framework UIKit -framework Foundation -framework CoreFoundation \
		-F"$(DARKOS6_SDK)/System/Library/PrivateFrameworks" -framework Preferences \
		-o $@
	"$(DARKOS6_LDID)" -S $@

stage: build/DarkOS6.dylib build/DarkOS6Prefs
	rm -rf build/stage
	mkdir -p build/stage/Library/MobileSubstrate/DynamicLibraries
	mkdir -p build/stage/Library/PreferenceBundles/DarkOS6Prefs.bundle
	mkdir -p build/stage/Library/PreferenceLoader/Entries
	cp packaging/DarkOS6.plist build/stage/Library/MobileSubstrate/DynamicLibraries/
	cp build/DarkOS6.dylib build/stage/Library/MobileSubstrate/DynamicLibraries/
	cp build/DarkOS6Prefs build/stage/Library/PreferenceBundles/DarkOS6Prefs.bundle/
	cp prefs/Resources/Info.plist prefs/Resources/entry.plist prefs/Resources/DarkOS6Prefs.plist \
		build/stage/Library/PreferenceBundles/DarkOS6Prefs.bundle/
	cp resources/DarkOS6.png resources/DarkOS6@2x.png \
		resources/DarkOS6Prefs.png resources/DarkOS6Prefs@2x.png resources/icon.png resources/icon@2x.png \
		build/stage/Library/PreferenceBundles/DarkOS6Prefs.bundle/
	cp prefs/Resources/DarkOS6Prefs.plist build/stage/Library/PreferenceLoader/Entries/
	cp resources/DarkOS6Prefs.png resources/DarkOS6Prefs@2x.png resources/icon.png resources/icon@2x.png \
		build/stage/Library/PreferenceLoader/Entries/
	cp -R packaging/DEBIAN build/stage/
	chmod 755 build/stage/DEBIAN/postinst build/stage/DEBIAN/prerm \
		build/stage/DEBIAN/preinst build/stage/DEBIAN/postrm
	chmod 644 build/stage/Library/PreferenceBundles/DarkOS6Prefs.bundle/*.plist \
		build/stage/Library/PreferenceBundles/DarkOS6Prefs.bundle/*.png \
		build/stage/Library/PreferenceLoader/Entries/*.png \
		build/stage/Library/PreferenceLoader/Entries/*.plist

deb: check stage
	dpkg-deb -Zgzip --root-owner-group --build build/stage \
		build/com.example.darkos6_$(DARKOS6_VERSION)_iphoneos-arm.deb
	@echo "built build/com.example.darkos6_$(DARKOS6_VERSION)_iphoneos-arm.deb"
