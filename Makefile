APP      := restez
BUNDLE   := restez.app
# The first code-signing identity on this Mac. Local use only, so no identity
# travels in the file; ad-hoc signing when the machine has none.
IDENTITY ?= $(shell security find-identity -v -p codesigning 2>/dev/null | awk -F'"' 'NF>2{print $$2; exit}')
SIGN_ID  := $(if $(IDENTITY),$(IDENTITY),-)
CONFIG   := release
# Command line tools only: the newer default build system needs Xcode's build
# specs, so ask for the native one explicitly.
SPM      := swift build --build-system native

.PHONY: build test bundle run install uninstall clean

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

uninstall:
	-pkill -x $(APP)
	-launchctl bootout gui/$(shell id -u)/app.restez.login
	rm -rf /Applications/$(BUNDLE)
	rm -rf $(BUNDLE)
	rm -f "$(HOME)/Library/LaunchAgents/app.restez.login.plist"
	-defaults delete app.restez

clean:
	rm -rf .build $(BUNDLE)
