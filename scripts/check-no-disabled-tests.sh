#!/usr/bin/env bash
# Are any tests switched off? A pass rate only means something if nothing was quietly excluded from it.
#
# A quality target of "99% of tests pass" is trivially met by a suite whose failures were disabled, so the
# claim has to be checked as its own measurement. This looks for the ways a test gets switched off in the
# build systems these repositories actually use - CTest, Qt Test, pytest, and the CI step that runs them -
# and reports what it finds, with the file and line, rather than a bare count.
#
#   check-no-disabled-tests.sh DIR [DIR...]        # scan
#   check-no-disabled-tests.sh --self-test         # prove the scan can see a switched-off test
#
# Exit status: 0 when no marker is present in the scanned trees, 1 when one is. `--self-test` exits 0 only
# if every planted marker was found, which is the control: a grep that matches nothing is not evidence.
set -uo pipefail

# Each pattern is one way of turning a test off, not one of configuring it: set_tests_properties by itself
# is everywhere (timeouts, fixtures, software-GL environments) and says nothing about exclusion.
# All patterns are POSIX extended regular expressions - grep -E - because [+()|?] mean nothing in BRE.
patterns=(
    'set_tests_properties\([^)]*PROPERTIES[[:space:]]+DISABLED'
    'set_tests_properties\([^)]*SKIP_REGULAR_EXPRESSION'
    'add_test\([^)]*COMMAND[[:space:]]+/dev/null'
    'QSKIP[[:space:]]*\('
    'QEXPECT_FAIL[[:space:]]*\('
    'pytest\.mark\.skip'
    'pytest\.mark\.xfail'
    '@unittest\.skip'
    'ctest[^|;&]*[[:space:]](-E|--exclude)([[:space:]]|$)'
    'ctest[^|;&]*[[:space:]]-R([[:space:]]|$)'
    'EXCLUDE_TESTS?'
    '--[Rr]un-filter[[:space:]]*='
)

scan() { # roots...
    local root pat hit
    for root in "$@"; do
        [ -d "$root" ] || { echo "skip $root: not a directory" >&2; continue; }
        for pat in "${patterns[@]}"; do
            while IFS= read -r hit; do
                [ -n "$hit" ] || continue
                printf 'FOUND\t%s\t%s\n' "$pat" "${hit:0:200}"
            done < <(grep -rInE --exclude-dir=.git --include='*.cpp' --include='*.h' --include='*.py' \
                            --include='*.cmake' --include='CMakeLists.txt' --include='*.yml' --include='*.yaml' \
                            --include='*.sh' --include='*.pri' --include='*.pro' -e "$pat" "$root" 2>/dev/null)
        done
    done
}

# This script's own fixtures below are literal disabled-test markers, so an audit that scanned them would
# report 13 findings that are not findings. The self-test feeds those lines to grep directly and never
# calls scan() on this file, so excluding it costs the control nothing; the exclusion is printed rather
# than silent, because a scan whose own source is invisible is otherwise indistinguishable from a clean tree.
self_path=$(cd "$(dirname "${BASH_SOURCE[0]}")" && printf '%s' "$(pwd)/$(basename "${BASH_SOURCE[0]}")")
# Matching is by filename, not by the absolute path: a scan started with a relative root (`.`) reports hits
# as `./scripts/...`, which does not begin with the absolute self_path, and the first version of this filter
# therefore let all 13 of this script's own fixtures through as findings. A second copy of this script in a
# scanned tree is the same case, not a different one: its fixtures are pattern definitions too.
self_re='(^|/)check-no-disabled-tests\.sh:[0-9]+:'

if [ "${1:-}" = "--self-test" ]; then
    work=$(mktemp -d)
    trap 'rm -rf "$work"' EXIT
    cat > "$work/planted.cmake" <<'EOF'
set_tests_properties(BrokenThing PROPERTIES DISABLED TRUE)
set_tests_properties(FlakyThing PROPERTIES SKIP_REGULAR_EXPRESSION "Timeout")
add_test(NAME Nothing COMMAND /dev/null)
EOF
    cat > "$work/planted.cpp" <<'EOF'
void Case::skipMe() { QSKIP("not on this platform"); }
void Case::knownBad() { QEXPECT_FAIL("", "still wrong", Continue); }
EOF
    cat > "$work/planted.py" <<'EOF'
@pytest.mark.skip(reason="broken")
@pytest.mark.xfail(strict=False)
@unittest.skip("no display")
def test_none(): pass
EOF
    cat > "$work/planted.yml" <<'EOF'
- run: ctest --output-on-failure -E "SlowTest"
- run: ctest -R "unit"
EOF
    cat > "$work/planted.pro" <<'EOF'
EXCLUDE_TESTS += tst_slowcase
EOF
    cat > "$work/planted.sh" <<'EOF'
gtest --run-filter=-FlakyCase.*
EOF
    found=$(scan "$work" | cut -f2 | sort -u)
    ok=0; bad=0
    for pat in "${patterns[@]}"; do
        # -e, not a bare argument: several patterns begin with "--" and grep would read them as options.
        if grep -qxF -e "$pat" <<<"$found"; then echo "ok   scan detects: $pat"; ok=$((ok + 1))
        else echo "MISS scan cannot see: $pat"; bad=$((bad + 1)); fi
    done
    echo "== self-test: $ok detected, $bad missed"
    [ "$bad" -eq 0 ] || exit 1
    exit 0
fi

[ $# -ge 1 ] || { echo "usage: $0 DIR [DIR...] | --self-test" >&2; exit 2; }
raw=$(scan "$@")
hits=$(printf '%s\n' "$raw" | awk -F'\t' -v re="$self_re" '$3 !~ re')
skipped=$(( $(printf '%s\n' "$raw" | grep -c .) - $(printf '%s\n' "$hits" | grep -c .) ))
[ "$skipped" -eq 0 ] || echo "NOTE  excluded $skipped line(s) from this script's own fixture heredocs: $self_path"
if [ -z "$hits" ]; then
    echo "== no switched-off test found in: $*"
    echo "scanned patterns: ${#patterns[@]}"
    exit 0
fi
printf '%s\n' "$hits" | awk -F'\t' '{printf "FOUND  %-58s %s\n", $2, $3}'
n=$(printf '%s\n' "$hits" | grep -c .)
echo "== $n marker(s) found in $(( $# )) tree(s) - a pass rate that excludes tests is not a pass rate"
exit 1
