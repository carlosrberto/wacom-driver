#!/bin/bash
# Runs the unit tests (the WacomDriver scheme's WacomDriverTests) and
# prints a short report: one line per test class, each failure with its file, line and
# message, compiler errors and warnings, and a total. xcodebuild's full
# output goes to build/test.log. Run by `make test`.
#
# Usage: scripts/test.sh        VERBOSE=1 scripts/test.sh  (xcodebuild's output as is)

set -uo pipefail

cd "$(dirname "$0")/.." || exit 1

# Only this Mac's architecture: platform=macOS alone matches arm64 and
# x86_64 ("Using the first of multiple matching destinations").
cmd=(xcodebuild -project WacomDriver.xcodeproj -scheme WacomDriver -destination "platform=macOS,arch=$(uname -m)" test)

if [ "${VERBOSE:-0}" = 1 ]; then
    exec "${cmd[@]}"
fi

mkdir -p build
log=build/test.log

if [ -t 1 ]; then
    green=$'\e[32m' red=$'\e[31m' yellow=$'\e[33m' dim=$'\e[2m' bold=$'\e[1m' reset=$'\e[0m'
else
    green='' red='' yellow='' dim='' bold='' reset=''
fi

echo "${dim}Building and running the unit tests (full output: $log)${reset}"

# LC_ALL=C: one invalid UTF-8 sequence in the output would
# otherwise stop awk, and with it tee and xcodebuild. Suite names are ASCII.
"${cmd[@]}" 2>&1 | tee "$log" | LC_ALL=C awk \
    -v root="$PWD" -v q="'" -v green="$green" -v red="$red" -v yellow="$yellow" -v dim="$dim" -v bold="$bold" -v reset="$reset" '
    # A compiler error or warning: /path/File.swift:12:5: error: message
    /^\/.*:[0-9]+:[0-9]+: (error|warning): / {
        if (seen[$0]++) next
        if (index($0, root "/") == 1) $0 = substr($0, length(root) + 2)
        print (($0 ~ /: error: /) ? red : yellow) $0 reset
        next
    }
    # A failed assertion: /path/File.swift:12: error: -[Target.Class testName] : message
    # (<unknown>:0 for a thrown error, a timeout or a crash)
    /^(\/.*|<unknown>):[0-9]+: error: -\[/ {
        line = $0
        loc = line; sub(/: error: .*/, "", loc); sub(/^.*\//, "", loc)
        name = line; sub(/^[^[]*\[[^ ]* /, "", name); sub(/\].*/, "", name)
        msg = line; sub(/^[^]]*\] : /, "", msg)
        failures[++nfail] = "    " red "✗ " name reset "  " dim loc reset "\n      " msg
        reported[name] = 1
        next
    }
    # A failed test with no error line above it: name it anyway.
    /^Test Case .-\[[^ ]+ [^]]+\]. failed/ {
        name = $0; sub(/^Test Case .-\[[^ ]+ /, "", name); sub(/\].*/, "", name)
        if (!(name in reported)) failures[++nfail] = "    " red "✗ " name reset "  " dim "(no message; see the log)" reset
        next
    }
    /^Test Suite .All tests. started/ { testing = 1 }
    # A test class finished; the next line has its counts.
    /^Test Suite .* (passed|failed) at / {
        suite = $0; sub("^Test Suite " q, "", suite); sub(q " (passed|failed) at .*", "", suite)
        status = ($0 ~ / failed at /) ? "failed" : "passed"
        want_counts = 1
        next
    }
    # "Executed 5 tests, with 0 failures (0 unexpected) in 0.008 (0.009) seconds",
    # or "…, with 1 test skipped and 0 failures …"
    want_counts && /Executed [0-9]+ tests?, with ([0-9]+ tests? skipped and )?[0-9]+ failures?/ {
        want_counts = 0
        match($0, /Executed [0-9]+/); n = substr($0, RSTART + 9, RLENGTH - 9) + 0
        match($0, /[0-9]+ failures?/); f = substr($0, RSTART, RLENGTH) + 0
        sk = 0; if (match($0, /[0-9]+ tests? skipped/)) sk = substr($0, RSTART, RLENGTH) + 0
        match($0, /in [0-9.]+ /); t = substr($0, RSTART + 3, RLENGTH - 4)
        if (suite == "All tests") { total = n; totalf = f; totalsk = sk; totalt = t; next }
        if (suite ~ /\.xctest$/) next
        skipped = sk ? sprintf(", %d skipped", sk) : ""
        if (status == "failed") {
            printf "  %s✗ %-34s%s %3d tests, %d failed%s\n", red, suite, reset, n, f, skipped
            for (i = 1; i <= nfail; i++) print failures[i]
        } else {
            printf "  %s✓%s %-34s %s%3d tests  %5.2fs%s%s\n", green, reset, suite, dim, n, t, skipped, reset
        }
        nfail = 0; split("", reported)
        next
    }
    /^\*\* (TEST|BUILD) (SUCCEEDED|FAILED) \*\*/ { result = $0 }
    END {
        # Failures outside any finished class (a crash mid-suite).
        for (i = 1; i <= nfail; i++) print failures[i]
        if (total != "") {
            if (totalf + 0 == 0) printf "\n%s%s✓ %d tests passed%s%s in %.1fs\n", bold, green, total - totalsk, reset, (totalsk ? sprintf(", %d skipped,", totalsk) : ""), totalt
            else printf "\n%s%s✗ %d of %d tests failed%s\n", bold, red, totalf, total, reset
        } else if (!testing) {
            printf "\n%s%s✗ The build failed before any test ran%s\n", bold, red, reset
        }
        if (result != "" && result !~ /SUCCEEDED/ && totalf + 0 == 0 && total != "")
            printf "%s%s%s\n", red, result, reset
    }'
status=${PIPESTATUS[0]}

if [ "$status" -ne 0 ]; then
    echo "${dim}xcodebuild exited with $status; the full output is in $log${reset}"
    # A failure the report can't explain (a crash, a signing or destination
    # error): show the end of the log.
    if ! LC_ALL=C grep -aqE '^(/.*|<unknown>):[0-9]+: error: | [1-9][0-9]* failures? \(' "$log"; then
        echo "${dim}Last lines of $log:${reset}"
        LC_ALL=C grep -avE '^[0-9]{4}-[0-9]{2}-[0-9]{2} ' "$log" | tail -20
    fi
fi
exit "$status"
