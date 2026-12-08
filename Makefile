APP      := restez
BUNDLE   := restez.app
IDENTITY ?= Apple Development: mateoppalacios@icloud.com (KXXR96Y993)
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
	codesign --force --sign "$(IDENTITY)" --identifier app.restez $(BUNDLE)

run: bundle
	open $(BUNDLE)

install: bundle
	-pkill -x $(APP)
	rm -rf /Applications/$(BUNDLE)
	cp -R $(BUNDLE) /Applications/
	open /Applications/$(BUNDLE)

uninstall:
	-pkill -x $(APP)
	rm -rf /Applications/$(BUNDLE)
	rm -rf $(BUNDLE)
	rm -f "$(HOME)/Library/LaunchAgents/app.restez.login.plist"

clean:
	rm -rf .build $(BUNDLE)
