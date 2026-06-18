APP       := mac-simple-tile
BUNDLE    := $(APP).app
BIN       := .build/release/$(APP)
BUNDLE_ID := br.com.leonardoferreira.mac-simple-tile
APPDIR    := /Applications
# Ad-hoc signing identity for dev. Swap to a Developer ID for notarized release.
SIGN_ID ?= -

# swift-testing ships inside the active developer dir, but on a Command Line
# Tools-only install (no full Xcode) SPM doesn't put it on the search/runtime
# path automatically. Derive the paths from `xcode-select -p` and feed them in.
# Harmless on a full-Xcode machine (where `swift test` also works bare).
DEVDIR   := $(shell xcode-select -p)
TEST_FW  := $(DEVDIR)/Library/Developer/Frameworks
TEST_LIB := $(DEVDIR)/Library/Developer/usr/lib
TEST_FLAGS := -Xswiftc -F -Xswiftc $(TEST_FW) \
	-Xlinker -F -Xlinker $(TEST_FW) \
	-Xlinker -rpath -Xlinker $(TEST_FW) \
	-Xlinker -rpath -Xlinker $(TEST_LIB)

.PHONY: build test lint format app run install release clean

build:
	swift build

test:
	swift test $(TEST_FLAGS)

lint:
	swift format lint -r -s Sources Tests Package.swift

format:
	swift format format -i -r Sources Tests Package.swift

# Assemble the signed .app bundle from the release binary.
app:
	swift build -c release
	rm -rf $(BUNDLE)
	mkdir -p $(BUNDLE)/Contents/MacOS
	cp $(BIN) $(BUNDLE)/Contents/MacOS/$(APP)
	cp Info.plist $(BUNDLE)/Contents/Info.plist
	codesign --force --sign "$(SIGN_ID)" \
		--entitlements $(APP).entitlements \
		--options runtime \
		$(BUNDLE)
	@echo "Built $(BUNDLE) (signed: $(SIGN_ID))"

# Build the bundle and launch it (LSUIElement → menubar, no Dock icon).
run: app
	open $(BUNDLE)

# Install into /Applications and launch. Quits any running copy, replaces the
# bundle, and resets the Accessibility grant — ad-hoc re-signing changes the
# code hash, which orphans the old grant and can leave a stale TCC entry that
# falsely looks granted. Resetting forces a clean re-prompt on launch.
install: app
	-pkill -f "$(APPDIR)/$(APP)" 2>/dev/null || true
	rm -rf "$(APPDIR)/$(BUNDLE)"
	cp -r $(BUNDLE) "$(APPDIR)/"
	-tccutil reset Accessibility $(BUNDLE_ID) 2>/dev/null || true
	open "$(APPDIR)/$(BUNDLE)"
	@echo "Installed to $(APPDIR). Grant Accessibility when prompted (menubar → ✓ Active)."

# Placeholder for the eventual Developer ID + notarytool path (deferred).
release:
	@echo "release (Developer ID sign + notarize) is deferred — see SPEC Open/Future"
	@exit 1

clean:
	rm -rf .build $(BUNDLE)
