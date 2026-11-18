# ============================================================================
# WacomDriver — Makefile
# ============================================================================
#
# Run `make help` (or just `make`) to see all available commands.
#
# GETTING STARTED (first time):
#   make setup          Install xcodegen, the git hooks, and generate the project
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
#   make bump-patch     0.1.0 → 0.1.1 (build +1); also bump-minor, bump-major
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

# --- Build ---

generate: ## Generate the Xcode project from project.yml
	xcodegen generate

# Short report: errors, warnings, the result and the app's path
# (scripts/build.sh); xcodebuild's full output goes to build/build-*.log,
# or to the terminal with VERBOSE=1.
build: ## Build debug version (short report; VERBOSE=1 for xcodebuild's output)
	@scripts/build.sh Debug

build-release: ## Build release version (short report; VERBOSE=1 for xcodebuild's output)
	@scripts/build.sh Release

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
run: build wacom-stop ## Stop Wacom's driver, build, and run ours (logs visible in terminal)
	@$(call find_app,Debug); \
	pkill -x $(APP_NAME) 2>/dev/null; sleep 0.3; \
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

# --- Wacom's official driver ---

wacom-stop: ## Stop Wacom's official driver for this login session
	@scripts/wacom-stop.sh

wacom-start: ## Start Wacom's official driver again (quits ours first)
	@pkill -x $(APP_NAME) 2>/dev/null || true
	@scripts/wacom-start.sh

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

setup: hooks ## Install xcodegen, the git hooks, and generate the project
	brew install xcodegen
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

.PHONY: decision check-docs icon generate build build-release clean clean-build test open run probe wacom-stop wacom-start bump-patch bump-minor bump-major version setup hooks help
.DEFAULT_GOAL := help
