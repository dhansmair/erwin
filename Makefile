PREFIX ?= $(HOME)/.local/bin
# Optional code-signing identity, e.g. `make install SIGN_ID=erwin-dev`, or set once in local.mk
# (git-ignored). With one, `build` and `install` also build Erwin.app, which erwind runs as with a
# grant of its own; without, erwind runs under the terminal's grant (devdocs/design.md, Releases).
SIGN_ID ?=
-include local.mk

APP_ID := io.github.dhansmair.erwin
# Builds Erwin.app in the bin folder $(1) with bundle ID $(2), name $(3) and placement $(4)
# (devtools/make-app). A development build is only bundled when signed, as an ad-hoc bundle would
# need the grant after every build; otherwise an old one is removed so `erwin` doesn't launch it.
# A release is bundled either way, ad hoc without SIGN_ID: the grant is then asked for again
# after each update.
define bundle
	$(if $(SIGN_ID),devtools/make-app "$(1)" "$(2)" "$(3)" "$(SIGN_ID)" $(4),rm -rf "$(1)/Erwin.app")
endef
define release_bundle
	devtools/make-app "$(1)" "$(2)" "$(3)" "$(or $(SIGN_ID),-)" $(4)
endef

# The Command Line Tools ship Swift Testing, but SwiftPM doesn't search for it there, nor for its
# macro plugin, which sits in a folder of its own. Only for them: Xcode finds its own, and a
# plugin of the Command Line Tools may not match Xcode's compiler.
CLT := /Library/Developer/CommandLineTools
ifeq ($(shell xcode-select -p),$(CLT))
CLT_DEV := $(CLT)/Library/Developer
TEST_FLAGS := \
	-Xswiftc -F -Xswiftc $(CLT_DEV)/Frameworks \
	-Xswiftc -plugin-path -Xswiftc $(CLT)/usr/lib/swift/host/plugins/testing \
	-Xlinker -F -Xlinker $(CLT_DEV)/Frameworks \
	-Xlinker -rpath -Xlinker $(CLT_DEV)/Frameworks \
	-Xlinker -rpath -Xlinker $(CLT_DEV)/usr/lib
endif

# The test targets and `check` are quiet by default, since their output is read by agents and costs
# tokens: a line per step, and the failing lines when one fails (devtools/quiet). `VERBOSE=1`
# shows everything.
# `$(call quiet,label)` prefixes a command; the label is what a quiet run prints for it.
quiet = $(if $(VERBOSE),,devtools/quiet '$(1)')

.PHONY: build test test-unit test-scenario format lint check release install clean

build:
	swift build
	$(call bundle,$(shell swift build --show-bin-path),$(APP_ID).dev,Erwin (development),in-place)

# FILTER, a regular expression, narrows any of the three to the tests whose name matches it:
# `make test-scenario FILTER=FocusSwitchLog`.
test:
	@$(call quiet,test$(if $(FILTER), FILTER=$(FILTER))) swift test $(TEST_FLAGS) $(if $(FILTER),--filter '$(FILTER)')

# The layers of devdocs/testing-strategy.md on their own: `test` runs both.
test-unit:
	@$(call quiet,test-unit$(if $(FILTER), FILTER=$(FILTER))) swift test $(TEST_FLAGS) --skip ErwinScenarioTests $(if $(FILTER),--filter '$(FILTER)')

# One --filter, since several match any of them.
test-scenario:
	@$(call quiet,test-scenario$(if $(FILTER), FILTER=$(FILTER))) swift test $(TEST_FLAGS) --filter 'ErwinScenarioTests\..*$(FILTER)'

format:
	swift format --in-place --recursive Sources Tests Package.swift

# SwiftLint needs the Command Line Tools' sourcekitd when full Xcode isn't installed.
lint:
	swift format lint --recursive --strict Sources Tests Package.swift
	TOOLCHAIN_DIR=$${TOOLCHAIN_DIR:-/Library/Developer/CommandLineTools} swiftlint --strict --quiet
	devtools/check-test-paths

# Everything the pre-commit hook checks, over the whole tree.
check:
	@$(call quiet,lint) $(MAKE) --no-print-directory lint
	@$(call quiet,test) $(MAKE) --no-print-directory test VERBOSE=1

# The products only: ErwinTestSupport imports ErwinServer with @testable, which a release build
# doesn't allow.
release:
	swift build -c release --product erwin
	swift build -c release --product erwind
	$(call release_bundle,$(shell swift build -c release --show-bin-path),$(APP_ID),Erwin,installed)

install: release
	mkdir -p $(PREFIX)
	cp .build/release/erwin .build/release/erwind $(PREFIX)/
	rm -rf $(PREFIX)/Erwin.app
	cp -R .build/release/Erwin.app $(PREFIX)/
ifneq ($(SIGN_ID),)
	codesign --force --sign "$(SIGN_ID)" $(PREFIX)/erwin $(PREFIX)/erwind
endif
	@echo "installed to $(PREFIX)"

clean:
	swift package clean
