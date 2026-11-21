# ============================================================================
# WacomDriver — Makefile
# ============================================================================
#
# Run `make help` (or just `make`) to see all available commands.
#
# GETTING STARTED (first time):
#   make setup          Install xcodegen and create-dmg, the git hooks, and generate the project
#
# DAILY DEVELOPMENT:
#   make run            Stop Wacom's driver, build, and run ours in the terminal
#   make build          Build without launching
#   make test           Check the docs, then run the unit tests
#   make open           Open the project in Xcode
#   make clean          Delete this checkout's build cache
#   make icon           Regenerate the app icon after editing TabletIcon.swift
#
# AFTER EDITING project.yml, or adding or removing .swift files:
#   make generate       Regenerate the Xcode project
#
# INSTALLING (on your own Mac):
#   make install        Build a signed release, copy it to /Applications, start
#                       it at login, and switch Wacom's driver off for good
#   make uninstall      Reverse all of that
#   make start / stop   Start or stop the installed copy
#
# WACOM'S OFFICIAL DRIVER (the two cannot run at the same time):
#   make wacom-stop     Stop it for this login session
#   make wacom-start    Start it again
#
# DOCS:
#   make decision TITLE="…"  New decision record in docs/decisions (+ index row)
#   make check-docs     Check decision records and plans (also run by make test)
#
# VERSIONING:
#   make version        Show current version and build number
#   make bump-patch     Bug fix release:      0.1.0 → 0.1.1 (build +1)
#   make bump-minor     New feature release:  0.1.0 → 0.2.0 (build +1)
#   make bump-major     Breaking change:      0.1.0 → 1.0.0 (build +1)
#                       Each bump updates project.yml and regenerates the
#                       Xcode project; make prepare writes CHANGELOG.md.
#
# RELEASING (run in order):
#   make bump-patch     1. Bump version (pick patch/minor/major)
#   make prepare        2. Update CHANGELOG, build (and notarize) release zip + dmg, commit
#   make release        3. Tag, push, and create GitHub Release
#
#   make undo-release   Undo the last release (GitHub release, tag, zip, commit)
#
# DISTRIBUTING (without GitHub Release):
#   make dist           Build release + create WacomDriver-<version>.zip for sharing
#   make dmg            Build release + create a drag-to-Applications WacomDriver-<version>.dmg
#
# ============================================================================

PROJECT = WacomDriver.xcodeproj
SCHEME = WacomDriver
APP_NAME = WacomDriver

# This checkout's build folders, from Xcode's own settings. Shell text for a
# recipe: $(call build_setting,Release,BUILT_PRODUCTS_DIR).
build_setting = $$(xcodebuild -project $(PROJECT) -scheme $(SCHEME) -configuration $(1) -showBuildSettings 2>/dev/null | awk -F' = ' '/^ *$(2) =/ {print $$2; exit}')
# Sets APP to this checkout's built $(1) app; fails if it hasn't been built.
define find_app
PRODUCTS="$(call build_setting,$(1),BUILT_PRODUCTS_DIR)"; \
[ -n "$$PRODUCTS" ] || { echo "Couldn't read the $(1) build folder from xcodebuild -showBuildSettings (run make generate?)" >&2; exit 1; }; \
APP="$$PRODUCTS/$(APP_NAME).app"; \
[ -d "$$APP" ] || { echo "No $(1) build at $$APP" >&2; exit 1; }
endef
# Sets DD to this checkout's DerivedData folder, or to nothing. A folder
# counts only if Xcode's own info.plist in it names this checkout's project.
define find_derived_data
BD="$(call build_setting,Debug,BUILD_DIR)"; DD=$${BD%/Build/Products}; \
[ -n "$$BD" ] && [ "$$DD" != "$$BD" ] && \
[ "$$(plutil -extract WorkspacePath raw "$$DD/info.plist" 2>/dev/null)" = "$(CURDIR)/$(PROJECT)" ] || DD=
endef

# Machine-specific settings, gitignored: e.g. GH for an account other than
# gh's active one. See Makefile.local.example.
-include Makefile.local

# GitHub CLI invocation used by `make release` / `make undo-release`. Make's
# shell doesn't load shell functions or aliases, so to release from another gh
# account set it in Makefile.local, e.g.
#   GH = GH_TOKEN=$$(gh auth token --user <account>) gh
GH ?= gh

# Code signing for release builds, from Makefile.local. Without SIGN_IDENTITY a
# release is signed ad hoc, like a debug build. With it, the release is signed
# with that identity, a secure timestamp and the hardened runtime, which is
# what notarization requires. It also leaves out the get-task-allow debugging
# entitlement Xcode adds to a plain build, which notarization rejects. Debug
# builds stay ad hoc: `make run` borrows the
# terminal's permissions, so they need no identity of their own.
SIGN_ARGS = $(if $(SIGN_IDENTITY),CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="$(SIGN_IDENTITY)" DEVELOPMENT_TEAM="$(TEAM_ID)" ENABLE_HARDENED_RUNTIME=YES OTHER_CODE_SIGN_FLAGS=--timestamp CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO)

# The installed copy's launch agent (scripts/install.sh).
AGENT_LABEL = com.carlosroberto.wacom-driver
AGENT = gui/$(shell id -u)/$(AGENT_LABEL)

# --- Build ---

generate: ## Generate the Xcode project from project.yml
	xcodegen generate

# Short report: errors, warnings, the result and the app's path
# (scripts/build.sh); xcodebuild's full output goes to build/build-*.log,
# or to the terminal with VERBOSE=1.
build: ## Build debug version (short report; VERBOSE=1 for xcodebuild's output)
	@scripts/build.sh Debug

build-release: ## Build universal release (ARM + Intel; short report, VERBOSE=1 for xcodebuild's output)
	@scripts/build.sh Release ARCHS="arm64 x86_64" $(SIGN_ARGS)

clean: ## Quit a running build and delete this checkout's DerivedData
	@pkill -x $(APP_NAME) 2>/dev/null || true
	@$(find_derived_data); \
	if [ -n "$$DD" ]; then echo "rm -rf $$DD"; rm -rf "$$DD"; \
	else echo "clean: found no DerivedData for this checkout (not built yet, or a custom build location); nothing deleted"; fi

clean-build: clean build ## Clean and rebuild

test: check-docs ## Run the docs checks, then the unit tests (short report; VERBOSE=1 for xcodebuild's output)
	@scripts/test.sh

check-docs: ## Check decision records and plans (numbering, status lines, indexes)
	@scripts/check-docs.sh

# --- Run ---

open: ## Open project in Xcode
	open $(PROJECT)

# Started as a child of the terminal, so macOS applies the terminal's
# Accessibility permission and an ad hoc signed build needs no grant of its own.
# Quits a running copy first: two drivers would post every click twice.
# An installed copy is stopped for the duration and started again afterwards
# (the trap also runs on Ctrl-C).
run: build wacom-stop ## Stop Wacom's driver, build, and run ours (logs visible in terminal)
	@$(call find_app,Debug); \
	launchctl kill TERM $(AGENT) 2>/dev/null; \
	pkill -x $(APP_NAME) 2>/dev/null; sleep 0.3; \
	trap 'launchctl kickstart $(AGENT) 2>/dev/null && echo "Started the installed copy again" || true' EXIT; \
	"$$APP/Contents/MacOS/$(APP_NAME)"

probe: build ## Print the tablet's raw reports for 10 seconds, posting no events
	@$(call find_app,Debug); "$$APP/Contents/MacOS/$(APP_NAME)" probe 10

# --- Icon ---

# The artwork is drawn in code (WacomDriver/TabletIcon.swift), shared by
# the menu bar item and the app icon.
icon: ## Regenerate the app icon from WacomDriver/TabletIcon.swift
	@mkdir -p build
	swiftc -O -o build/generate-icon WacomDriver/TabletIcon.swift scripts/generate-icon/main.swift
	build/generate-icon WacomDriver/Assets.xcassets/AppIcon.appiconset
	@echo "Icon updated. Rebuild to see changes."

# --- Install ---

install: build-release ## Build a release, install it in /Applications, start it at login, switch Wacom's driver off
	@$(call find_app,Release); scripts/install.sh "$$APP"

uninstall: ## Remove the installed app and its launch agent, switch Wacom's driver back on
	@scripts/uninstall.sh

start: ## Start the installed copy (it also starts at login)
	@launchctl kickstart $(AGENT) && echo "Started"

stop: ## Stop the installed copy until the next login or make start
	@launchctl kill TERM $(AGENT) && echo "Stopped"

# --- Wacom's official driver ---

wacom-stop: ## Stop Wacom's official driver for this login session
	@scripts/wacom-stop.sh

wacom-start: ## Start Wacom's official driver again (quits ours first)
	@pkill -x $(APP_NAME) 2>/dev/null || true
	@scripts/wacom-start.sh

# --- Distribution ---

dist: build-release ## Build release (notarized if NOTARY_PROFILE is set) and create a version-stamped distributable zip
	@$(MAKE) --no-print-directory notarize-app package-zip

dmg-background: ## Regenerate the DMG background image (scripts/dmg-background.png)
	swift scripts/generate-dmg-background.swift

dmg: build-release ## Build release (notarized if NOTARY_PROFILE is set) and create a styled drag-to-Applications DMG
	@$(MAKE) --no-print-directory notarize-app package-dmg

# Packaging only, from the Release build already there: dist and dmg build
# first; prepare builds once, then runs both.
# Notarizes the Release build in place and staples its ticket, so the zip and
# the DMG made from it both carry a notarized app. Skipped without
# NOTARY_PROFILE (Makefile.local); needs SIGN_IDENTITY to be a Developer ID.
notarize-app:
	@if [ -z "$(NOTARY_PROFILE)" ]; then echo "Not notarizing: NOTARY_PROFILE is not set (see Makefile.local.example)"; exit 0; fi; \
	$(call find_app,Release); \
	scripts/notarize.sh "$$APP" "$(NOTARY_PROFILE)"

package-zip:
	@$(call find_app,Release); \
	rm -f $(APP_NAME)-$(CUR_VERSION).zip && \
	cd "$$(dirname "$$APP")" && zip -qr "$(CURDIR)/$(APP_NAME)-$(CUR_VERSION).zip" "$(APP_NAME).app" && \
	echo "Created $(APP_NAME)-$(CUR_VERSION).zip"

package-dmg:
	@command -v create-dmg >/dev/null || { echo "create-dmg not found — run: brew install create-dmg" >&2; exit 1; }
	@$(call find_app,Release); \
	rm -f $(APP_NAME)-$(CUR_VERSION).dmg && \
	STAGE=$$(mktemp -d) && cp -R "$$APP" "$$STAGE/" && \
	create-dmg \
		--volname "Wacom Driver $(CUR_VERSION)" \
		--background scripts/dmg-background.png \
		--window-pos 200 120 \
		--window-size 660 420 \
		--icon-size 120 \
		--icon "$(APP_NAME).app" 165 210 \
		--hide-extension "$(APP_NAME).app" \
		--app-drop-link 495 210 \
		--no-internet-enable \
		"$(APP_NAME)-$(CUR_VERSION).dmg" "$$STAGE"; \
	status=$$?; rm -rf "$$STAGE"; \
	[ $$status -eq 0 ] && echo "Created $(APP_NAME)-$(CUR_VERSION).dmg" || exit $$status
	@# The disk image is what gets downloaded, so it is signed and notarized too.
	@if [ -n "$(SIGN_IDENTITY)" ]; then codesign --sign "$(SIGN_IDENTITY)" --timestamp "$(APP_NAME)-$(CUR_VERSION).dmg"; fi
	@if [ -n "$(NOTARY_PROFILE)" ]; then scripts/notarize.sh "$(APP_NAME)-$(CUR_VERSION).dmg" "$(NOTARY_PROFILE)"; fi

release-notes: ## Generate grouped release notes from commits since last tag
	@echo "## What's New in v$(CUR_VERSION)"; echo ""; \
	LAST_TAG=$$(git describe --tags --abbrev=0 2>/dev/null || echo ""); \
	if [ -n "$$LAST_TAG" ]; then echo "**Full Changelog**: $$LAST_TAG...v$(CUR_VERSION)"; echo ""; fi; \
	bash scripts/changelog.sh

prepare: ## Update changelog, commit, and build the release zip + dmg
	@DATE=$$(date +%Y-%m-%d) && \
	BODY="$$(bash scripts/changelog.sh)" && \
	{ echo "# Changelog"; echo ""; echo "All notable changes to this project will be documented in this file."; echo ""; \
	  echo "## [$(CUR_VERSION)] - $$DATE"; echo ""; printf '%s\n' "$$BODY"; echo ""; \
	  tail -n +5 CHANGELOG.md; } > CHANGELOG.tmp && \
	mv CHANGELOG.tmp CHANGELOG.md && \
	echo "CHANGELOG.md updated"
	$(MAKE) build-release
	$(MAKE) --no-print-directory notarize-app
	$(MAKE) --no-print-directory package-zip
	$(MAKE) --no-print-directory package-dmg
	git add project.yml CHANGELOG.md WacomDriver.xcodeproj
	git commit -m "chore(release): v$(CUR_VERSION)"
	@echo "Ready. Run 'make release' to tag and publish to GitHub."

release: ## Tag, push, and create GitHub release (notes from CHANGELOG; one push so tests run once)
	@NOTES=$$(awk '/^## \[$(CUR_VERSION)\]/{f=1;next} /^## \[/{f=0} f' CHANGELOG.md); \
	if [ -z "$$NOTES" ]; then \
		echo "No CHANGELOG section for $(CUR_VERSION) — run 'make prepare' first." >&2; exit 1; \
	fi; \
	git tag -a "v$(CUR_VERSION)" -m "Release v$(CUR_VERSION)" && \
	{ git push --atomic --follow-tags || { git tag -d "v$(CUR_VERSION)" >/dev/null; echo "Push failed (tests?); nothing was pushed (--atomic) and the local tag v$(CUR_VERSION) is deleted, so make release can run again." >&2; exit 1; }; } && \
	$(GH) release create "v$(CUR_VERSION)" $(APP_NAME)-$(CUR_VERSION).zip $(APP_NAME)-$(CUR_VERSION).dmg \
		--title "v$(CUR_VERSION)" \
		--notes "$$NOTES" && \
	rm -f $(APP_NAME)-$(CUR_VERSION).zip $(APP_NAME)-$(CUR_VERSION).dmg && \
	echo "Published v$(CUR_VERSION) to GitHub Releases (notes from CHANGELOG; local zip + dmg removed)"

undo-release: ## Undo the last release: delete the GitHub release, tag (local+remote), zip, and the release commit
	@echo "Undoing release v$(CUR_VERSION)…"
	-@$(GH) release delete "v$(CUR_VERSION)" --yes --cleanup-tag
	-@git tag -d "v$(CUR_VERSION)" 2>/dev/null
	-@rm -f $(APP_NAME)-$(CUR_VERSION).zip $(APP_NAME)-$(CUR_VERSION).dmg
	@if [ "$$(git log -1 --format=%s)" = "chore(release): v$(CUR_VERSION)" ]; then \
		echo "Dropping the 'chore(release): v$(CUR_VERSION)' commit and rewinding origin…"; \
		git reset --hard HEAD~1 && \
		git push --no-verify --force-with-lease origin "$$(git rev-parse --abbrev-ref HEAD)"; \
	else \
		echo "HEAD is not 'chore(release): v$(CUR_VERSION)' — left git history untouched."; \
	fi
	@echo "Undone v$(CUR_VERSION)."

# --- Version ---

CUR_VERSION = $(shell grep 'MARKETING_VERSION' project.yml | head -1 | sed 's/.*"\(.*\)"/\1/')
CUR_BUILD = $(shell grep 'CURRENT_PROJECT_VERSION' project.yml | head -1 | sed 's/.*"\(.*\)"/\1/')

bump-patch: ## Bump patch version (0.1.0 → 0.1.1)
	@NEW=$$(echo $(CUR_VERSION) | awk -F. '{printf "%d.%d.%d", $$1, $$2, $$3+1}') && \
	BUILD=$$(($(CUR_BUILD) + 1)) && \
	$(call do-bump,$$NEW,$$BUILD)
	@xcodegen generate --quiet

bump-minor: ## Bump minor version (0.1.x → 0.2.0)
	@NEW=$$(echo $(CUR_VERSION) | awk -F. '{printf "%d.%d.0", $$1, $$2+1}') && \
	BUILD=$$(($(CUR_BUILD) + 1)) && \
	$(call do-bump,$$NEW,$$BUILD)
	@xcodegen generate --quiet

bump-major: ## Bump major version (0.x.x → 1.0.0)
	@NEW=$$(echo $(CUR_VERSION) | awk -F. '{printf "%d.0.0", $$1+1}') && \
	BUILD=$$(($(CUR_BUILD) + 1)) && \
	$(call do-bump,$$NEW,$$BUILD)
	@xcodegen generate --quiet

# Shared bump logic: updates project.yml version and build number
define do-bump
	sed -i '' 's/MARKETING_VERSION: "$(CUR_VERSION)"/MARKETING_VERSION: "'$(1)'"/' project.yml && \
	sed -i '' 's/CURRENT_PROJECT_VERSION: "$(CUR_BUILD)"/CURRENT_PROJECT_VERSION: "'$(2)'"/' project.yml && \
	echo "$(1) (build $(2))"
endef

version: ## Show current version
	@echo "$(CUR_VERSION) (build $(CUR_BUILD))"

# --- Utilities ---

setup: hooks ## Install dependencies (xcodegen, create-dmg), git hooks, and generate the project
	brew install xcodegen create-dmg
	xcodegen generate
	@echo "Ready. Run 'make run' to try the driver."

hooks: ## Install git hooks (commit-msg checks the message; pre-push runs the tests)
	@git config core.hooksPath .githooks
	@echo "Git hooks installed (core.hooksPath = .githooks): commit-msg checks the message format, pre-push runs the tests."

# --- Docs ---

decision: ## New decision record: make decision TITLE="What was decided" (docs/decisions)
	@T=$$(printf '%s' "$$TITLE" | tr -s '[:space:]' ' ' | sed -E 's/^ +//; s/ +$$//'); \
	[ -n "$$T" ] || { echo 'Usage: make decision TITLE="What was decided"' >&2; exit 1; }; \
	case "$$T" in *'|'*) echo 'make decision: TITLE cannot contain "|" (it breaks the index table)' >&2; exit 1;; esac; \
	SLUG=$$(printf '%s' "$$T" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9' '-' | sed -E 's/^-+//; s/-+$$//'); \
	[ -n "$$SLUG" ] || { echo 'make decision: TITLE needs letters or digits for the file name' >&2; exit 1; }; \
	LAST=$$(ls docs/decisions | sed -n -E 's/^([0-9]{4})-.*\.md$$/\1/p' | sort | tail -1); \
	N=$$(printf '%04d' $$(( 10#$${LAST:-0} + 1 ))); \
	F=docs/decisions/$$N-$$SLUG.md; \
	TITLE=$$T; \
	printf '# %s. %s\n\n- Status: accepted\n- Date: %s\n\n## Context\n\n## Decision\n\n## Alternatives\n\n## Consequences\n' \
	  "$$N" "$$TITLE" "$$(date +%Y-%m-%d)" > "$$F" && \
	printf '| [%s](%s) | %s |\n' "$$N" "$$N-$$SLUG.md" "$$TITLE" >> docs/decisions/README.md && \
	echo "Created $$F and added it to the index in docs/decisions/README.md. Commit it with the change it records."

# --- Help ---

help: ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(firstword $(MAKEFILE_LIST)) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-18s\033[0m %s\n", $$1, $$2}'

.PHONY: notarize-app install uninstall start stop dist dmg package-zip package-dmg dmg-background release-notes prepare release undo-release decision check-docs icon generate build build-release clean clean-build test open run probe wacom-stop wacom-start bump-patch bump-minor bump-major version setup hooks help
.DEFAULT_GOAL := help
