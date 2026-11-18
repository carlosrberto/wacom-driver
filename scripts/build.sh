#!/bin/bash
# Builds the WacomDriver scheme and prints a short report: compiler and linker
# errors and warnings (deduplicated, paths relative to the repo), how many
# Swift files were compiled, the result with its time, and the built app's
# path. xcodebuild's full output goes to build/build-<configuration>.log.
# Run by `make build` and `make build-release`; the same idea as
# scripts/test.sh.
#
# Usage: scripts/build.sh <Debug|Release> [xcodebuild arguments...]
#        VERBOSE=1 scripts/build.sh Debug   (xcodebuild's output as is)

set -uo pipefail

cd "$(dirname "$0")/.." || exit 1

config=${1:?usage: scripts/build.sh <Debug|Release> [xcodebuild arguments...]}
shift
cmd=(xcodebuild -project WacomDriver.xcodeproj -scheme WacomDriver -configuration "$config" "$@" build)

if [ "${VERBOSE:-0}" = 1 ]; then
    exec "${cmd[@]}"
fi

mkdir -p build
log="build/build-$(echo "$config" | tr '[:upper:]' '[:lower:]').log"

if [ -t 1 ]; then
    green=$'\e[32m' red=$'\e[31m' yellow=$'\e[33m' dim=$'\e[2m' bold=$'\e[1m' reset=$'\e[0m' live=1
else
    green='' red='' yellow='' dim='' bold='' reset='' live=0
fi

extra=${*:+ $*}
echo "${dim}Building WacomDriver ($config$extra; full output: $log)${reset}"
start=$SECONDS
summary=$(mktemp)

# LC_ALL=C: an invalid UTF-8 sequence in the output would otherwise stop awk,
# and with it tee and xcodebuild.
"${cmd[@]}" 2>&1 | tee "$log" | LC_ALL=C awk \
    -v root="$PWD" -v home="$HOME" -v live="$live" -v summary="$summary" \
    -v green="$green" -v red="$red" -v yellow="$yellow" -v dim="$dim" -v reset="$reset" '
    function clear_status() { if (live && shown) { printf "\r\033[K"; shown = 0 } }
    function status(text) { if (live) { printf "\r\033[K%s  %s%s", dim, text, reset; fflush(); shown = 1 } }
    function count_file(name) {
        sub(/^.*\//, "", name)
        if (!(name in compiled)) { compiled[name] = 1; ncompiled++ }
        status(sprintf("Compiling… %d Swift files", ncompiled))
    }
    function report(line, is_error) {
        if (seen[line]++) return
        if (index(line, root "/") == 1) line = substr(line, length(root) + 2)
        clear_status()
        print (is_error ? red : yellow) line reset
        if (is_error) errors++; else warnings++
    }
    # The built app: the first path to it in the log (any step that writes
    # into it names it, even in a build with nothing to compile).
    app == "" && match($0, /\/[^ ]*\/Build\/Products\/[^\/ ]+\/WacomDriver\.app/) {
        app = substr($0, RSTART, RLENGTH)
        if (index(app, home "/") == 1) app = "~" substr(app, length(home) + 1)
    }
    # Swift files compiled, counted once across architectures. Debug compiles
    # one file per line; Release compiles a whole module per line:
    # "SwiftCompile normal arm64 Compiling\ A.swift,\ B.swift /path/A.swift …"
    /^SwiftCompile normal [^ ]+ \/.*\.swift / {
        count_file($4)
        next
    }
    /^SwiftCompile normal [^ ]+ Compiling\\ / {
        names = $0; sub(/^SwiftCompile normal [^ ]+ Compiling\\ /, "", names); sub(/ \/.*/, "", names)
        n = split(names, list, /,\\ /)
        for (i = 1; i <= n; i++) count_file(list[i])
        next
    }
    /^(Ld|Link) / { status("Linking…"); next }
    /^(CodeSign|Sign) / { status("Signing…"); next }
    # A diagnostic at a source location: /path/File.swift:12:5: error: message
    /^\/.*:[0-9]+(:[0-9]+)?: (error|warning): / { report($0, $0 ~ /: error: /); next }
    # A diagnostic without a location (linker, signing, xcodebuild itself).
    /^(error|warning|ld: (error|warning)|clang: error|xcodebuild: error)[: ]/ {
        report($0, $0 ~ /error/); next
    }
    END {
        clear_status()
        printf "%d|%d|%d|%s\n", errors, warnings, ncompiled, app > summary
    }'
status=${PIPESTATUS[0]}
elapsed=$((SECONDS - start))

IFS='|' read -r errors warnings compiled app < "$summary" 2>/dev/null || true
rm -f "$summary"
case ${compiled:-0} in
    0) files=", nothing to compile" ;;
    1) files=", 1 Swift file compiled" ;;
    *) files=", $compiled Swift files compiled" ;;
esac
warned=$([ "${warnings:-0}" -gt 0 ] && echo ", ${yellow}${warnings} warning$([ "$warnings" -gt 1 ] && echo s)${reset}" || true)

# A build with nothing to do never names the app; ask xcodebuild where it is.
if [ "$status" -eq 0 ] && [ -z "${app:-}" ]; then
    products=$(xcodebuild -project WacomDriver.xcodeproj -scheme WacomDriver -configuration "$config" "$@" -showBuildSettings 2>/dev/null |
        awk -F' = ' '/^ *BUILT_PRODUCTS_DIR =/ {print $2; exit}')
    [ -n "$products" ] && [ -d "$products/WacomDriver.app" ] && app=${products/#$HOME/\~}/WacomDriver.app
fi

if [ "$status" -eq 0 ]; then
    echo "${bold}${green}✓ $config build succeeded${reset} in ${elapsed}s${files}${warned}"
    [ -n "${app:-}" ] && echo "  ${dim}${app}${reset}"
else
    echo "${bold}${red}✗ $config build failed${reset} after ${elapsed}s${warned}"
    echo "${dim}xcodebuild exited with $status; the full output is in $log${reset}"
    # A failure with no error line to show (a destination, package or signing
    # problem): print the end of the log.
    if [ "${errors:-0}" -eq 0 ]; then
        echo "${dim}Last lines of $log:${reset}"
        LC_ALL=C grep -avE '^[0-9]{4}-[0-9]{2}-[0-9]{2} ' "$log" | tail -20
    fi
fi
exit "$status"
