#!/bin/bash
# Checks the decision records (docs/decisions) and plans (docs/plans):
#
#   records  named NNNN-kebab-title.md, numbered 0001.. with no gaps;
#            "# NNNN. Title" first, then "- Status: …" and "- Date: YYYY-MM-DD";
#            the Context, Decision, Alternatives and Consequences sections in order;
#            a status of accepted / superseded by [NNNN](…) / accepted, supersedes
#            [NNNN](…), whose links point at existing records;
#            listed in docs/decisions/README.md's index, once each, in order,
#            with the record's title.
#   plans    every docs/plans/*.md (README aside) has a "**Status:** proposed",
#            "in progress" or "blocked" line near the top, and a row in
#            docs/plans/README.md whose status starts with the same word(s).
#
# Run by `make test` (so by the pre-push hook too) and `make check-docs`.
# Prints every problem found, exits 1 if there was any.

set -u
cd "$(dirname "$0")/.." || exit 1

DECISIONS=docs/decisions
PLANS=docs/plans
errors=0

fail() {
    echo "check-docs: $*" >&2
    errors=$((errors + 1))
}

# --- Decision records -------------------------------------------------------

index="$DECISIONS/README.md"
[ -f "$index" ] || fail "$index is missing"

# The index rows, in order: "NNNN<TAB>file<TAB>title".
index_rows=$(sed -n -E 's/^\| \[([0-9]{4})\]\(([^)]+)\) \| (.*[^ ]) *\|$/\1	\2	\3/p' "$index" 2>/dev/null)

expected=1
for f in "$DECISIONS"/*.md; do
    base=$(basename "$f")
    [ "$base" = README.md ] && continue

    if ! printf '%s' "$base" | grep -Eq '^[0-9]{4}-[a-z0-9]+(-[a-z0-9]+)*\.md$'; then
        fail "$f: name must be NNNN-lowercase-kebab-title.md"
        continue
    fi

    num=${base%%-*}
    want=$(printf '%04d' "$expected")
    if [ "$num" != "$want" ]; then
        fail "$f: expected number $want (records are numbered 0001.. with no gaps or repeats)"
    fi
    expected=$((10#$num + 1))

    line1=$(sed -n 1p "$f")
    line3=$(sed -n 3p "$f")
    line4=$(sed -n 4p "$f")

    title=${line1#"# $num. "}
    title_ok=1
    if [ "$title" = "$line1" ] || [ -z "$title" ]; then
        fail "$f:1: first line must be \"# $num. Title\""
        title="Title"
        title_ok=0
    fi

    status_re='^- Status: (accepted|superseded by \[[0-9]{4}\]\([0-9]{4}-[^)]+\.md\)|accepted, supersedes \[[0-9]{4}\]\([0-9]{4}-[^)]+\.md\))$'
    if ! printf '%s' "$line3" | grep -Eq "$status_re"; then
        fail "$f:3: expected \"- Status: accepted\", \"- Status: superseded by [NNNN](NNNN-….md)\" or \"- Status: accepted, supersedes [NNNN](NNNN-….md)\""
    else
        # Each linked record exists, and its number matches its link text.
        for link in $(printf '%s' "$line3" | grep -Eo '\[[0-9]{4}\]\([^)]+\)'); do
            n=$(printf '%s' "$link" | sed -E 's/^\[([0-9]{4})\].*/\1/')
            target=$(printf '%s' "$link" | sed -E 's/^.*\(([^)]+)\)$/\1/')
            [ -f "$DECISIONS/$target" ] || fail "$f:3: links to $target, which doesn't exist"
            [ "${target%%-*}" = "$n" ] || fail "$f:3: [$n] links to $target"
        done
    fi

    if ! printf '%s' "$line4" | grep -Eq '^- Date: [0-9]{4}-[0-9]{2}-[0-9]{2}$'; then
        fail "$f:4: expected \"- Date: YYYY-MM-DD\""
    fi

    # Level-2 headings outside fenced code blocks. A fence is closed only by
    # the same kind it was opened with (``` or ~~~).
    sections=$(awk '
        /^ ? ? ?(```|~~~)/ {
            kind = ($0 ~ /^ ? ? ?```/) ? "backticks" : "tildes"
            if (fence == "") { fence = kind; next }
            if (kind == fence) { fence = ""; next }
        }
        fence == "" && /^## / { printf "%s|", $0 }' "$f")
    if [ "$sections" != "## Context|## Decision|## Alternatives|## Consequences|" ]; then
        fail "$f: sections must be ## Context, ## Decision, ## Alternatives, ## Consequences, in that order (found: ${sections:-none})"
    fi

    row=$(printf '%s\n' "$index_rows" | awk -F '\t' -v n="$num" '$1 == n')
    rows=$(printf '%s' "$row" | grep -c . )
    if [ "$rows" -eq 0 ]; then
        fail "$index: no index row for $num (add: | [$num]($base) | $title |)"
    elif [ "$rows" -gt 1 ]; then
        fail "$index: $num is listed $rows times"
    else
        link=$(printf '%s' "$row" | cut -f2)
        text=$(printf '%s' "$row" | cut -f3)
        [ "$link" = "$base" ] || fail "$index: $num links to $link, expected $base"
        [ "$title_ok" -eq 0 ] || [ "$text" = "$title" ] || fail "$index: $num's title is \"$text\", the record's is \"$title\""
    fi
done

# Index rows for records that don't exist, and the order.
prev=0
while IFS='	' read -r n link _; do
    [ -z "$n" ] && continue
    [ -f "$DECISIONS/$link" ] || fail "$index: row $n links to $link, which doesn't exist"
    [ $((10#$n)) -gt "$prev" ] || fail "$index: row $n is out of order"
    prev=$((10#$n))
done <<EOF
$index_rows
EOF

# --- Plans --------------------------------------------------------------------

plans_index="$PLANS/README.md"
[ -f "$plans_index" ] || fail "$plans_index is missing"

for f in "$PLANS"/*.md; do
    base=$(basename "$f")
    [ "$base" = README.md ] && continue

    status=$(head -n 10 "$f" | sed -n -E 's/^\*\*Status:\*\* (proposed|in progress|blocked)([ .,:;(]|$).*/\1/p' | head -n 1)
    if [ -z "$status" ]; then
        fail "$f: needs a \"**Status:** proposed|in progress|blocked …\" line in its first 10 lines"
    fi

    row=$(grep -F "]($base) |" "$plans_index" 2>/dev/null | grep -E '^\| \[[^]]+\]\(' | head -n 1)
    if [ -z "$row" ]; then
        fail "$plans_index: no row for $base"
    elif [ -n "$status" ]; then
        row_status=$(printf '%s' "$row" | awk -F '|' '{gsub(/^ +| +$/, "", $3); print $3}')
        case "$row_status" in
            "$status"*) ;;
            *) fail "$plans_index: $base's status is \"$row_status\", the plan says \"$status\"" ;;
        esac
    fi
done

# Plan rows that point at missing files.
while read -r link; do
    [ -z "$link" ] && continue
    [ -f "$PLANS/$link" ] || fail "$plans_index: links to $link, which doesn't exist"
done <<EOF
$(grep -Eo '^\| \[[^]]+\]\([^)]+\.md\)' "$plans_index" 2>/dev/null | sed -E 's/.*\(([^)]+)\)$/\1/')
EOF

if [ "$errors" -gt 0 ]; then
    echo "check-docs: $errors problem(s)" >&2
    exit 1
fi
echo "check-docs: decision records and plans OK"
