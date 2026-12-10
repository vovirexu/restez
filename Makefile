APP      := restez
BUNDLE   := restez.app
# The first code-signing identity on this Mac. Local use only, so no identity
# travels in the file; ad-hoc signing when the machine has none.
IDENTITY ?= $(shell security find-identity -v -p codesigning 2>/dev/null | awk -F'"' 'NF>2{print $$2; exit}')
SIGN_ID  := $(if $(IDENTITY),$(IDENTITY),-)
CONFIG   := release
# dmgbuild paints the installer window. Install it with pip3 install dmgbuild.
DMGBUILD ?= dmgbuild
# Optional: make dist VERSION=1.1.0 stamps the bundle without touching the plist.
VERSION  ?=
# Command line tools only: the newer default build system needs Xcode's build
# specs, so ask for the native one explicitly.
SPM      := swift build --build-system native

.PHONY: build test bundle run install uninstall dist clean

build:
	$(SPM) -c $(CONFIG) --product $(APP)

test:
	swift run --build-system native -c debug restez-checks

bundle: build
	rm -rf $(BUNDLE)
	mkdir -p $(BUNDLE)/Contents/MacOS $(BUNDLE)/Contents/Resources
	cp .build/$(CONFIG)/$(APP) $(BUNDLE)/Contents/MacOS/$(APP)
	cp Info.plist $(BUNDLE)/Contents/Info.plist
	codesign --force --sign "$(SIGN_ID)" --identifier app.restez $(BUNDLE)

run: bundle
	open $(BUNDLE)

install: bundle
	-pkill -x $(APP)
	rm -rf /Applications/$(BUNDLE)
	cp -R $(BUNDLE) /Applications/
	open /Applications/$(BUNDLE)

# The release carries two files: this zip for the in-app updater, and the DMG
# people install from. One universal app, ad-hoc signed so no machine's
# identity travels in it.
dist:
	rm -rf dist $(BUNDLE)
	mkdir -p dist
	$(SPM) -c $(CONFIG) --product $(APP)
	$(SPM) -c $(CONFIG) --product $(APP) --triple x86_64-apple-macosx26.0 --scratch-path .build/x86
	lipo -create .build/$(CONFIG)/$(APP) .build/x86/$(CONFIG)/$(APP) -output dist/$(APP)
	mkdir -p $(BUNDLE)/Contents/MacOS $(BUNDLE)/Contents/Resources
	cp dist/$(APP) $(BUNDLE)/Contents/MacOS/$(APP)
	cp Info.plist $(BUNDLE)/Contents/Info.plist
	@if [ -n "$(VERSION)" ]; then \
		/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $(VERSION)" $(BUNDLE)/Contents/Info.plist; \
		/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $(VERSION)" $(BUNDLE)/Contents/Info.plist; \
	fi
	codesign --force --sign - --identifier app.restez $(BUNDLE)
	ditto -c -k --keepParent $(BUNDLE) dist/restez.zip
	@command -v "$(DMGBUILD)" >/dev/null 2>&1 || { \
		echo "dmgbuild is missing. Install it with: python3 -m pip install --user dmgbuild" >&2; exit 1; }
	"$(DMGBUILD)" -s docs/dmg-settings.py restez dist/restez.dmg
	@echo "dist/restez.zip and dist/restez.dmg ready"

uninstall:
	-pkill -x $(APP)
	-launchctl bootout gui/$(shell id -u)/app.restez.login
	rm -rf /Applications/$(BUNDLE)
	rm -rf $(BUNDLE)
	rm -f "$(HOME)/Library/LaunchAgents/app.restez.login.plist"
	-defaults delete app.restez

clean:
	rm -rf .build $(BUNDLE)
