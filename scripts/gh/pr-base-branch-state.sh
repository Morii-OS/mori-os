#!/usr/bin/env bash
# Are the branches the open pull requests merge *into* themselves landed on main?
#
# collect-pr-containment.sh measures pull-request heads. It cannot answer the question that decides
# whether a chained pull request is actionable at all: 21 of the open pull requests target a sibling
# branch rather than main, so their mergeability depends on a branch no pull request is tracking. If
# that branch is already merged, the chained pull request still carries its own commits and should be
# retargeted at main; if it is not merged, the pull request is a link in a chain that has to merge in
# order.
#
# GitHub's compare endpoint answers both directions with total_commits, which is the only field it
# fills reliably: ahead_by_count and behind_by_count come back null on these repositories. The status
# in `compare/main...BRANCH` is read from the branch's side, so `behind` and `identical` mean the
# branch holds nothing main is missing - it is merged.
#
#   pr-base-branch-state.sh PAIRS.tsv OUT.tsv
#
# PAIRS.tsv: two tab-separated columns, repository and branch name, one pair per line (duplicates are
# collapsed). OUT.tsv is written with a header. Nothing here changes a branch or a pull request.
#
# A failed API call is never reported as a missing branch: `exists=unknown` rows are written and the
# script exits non-zero, because an unauthenticated run otherwise looks exactly like evidence that the
# base branches have been deleted.
set -uo pipefail

[ $# -ge 2 ] || { echo "usage: $0 PAIRS.tsv OUT.tsv" >&2; exit 2; }
pairs=$1 out=$2
[ -r "$pairs" ] || { echo "cannot read $pairs" >&2; exit 2; }

urlenc() { python3 -c 'import sys,urllib.parse;print(urllib.parse.quote(sys.argv[1],safe=""))' "$1"; }

# compare REPO BASE...HEAD -> "<total_commits>\t<status>", empty on failure
compare() {
    gh api "repos/Morii-OS/$1/compare/$2...$3" --jq '[(.total_commits|tostring), .status] | @tsv' 2>/dev/null | head -1
}

# branch -> how many open pull requests ask to merge into it
declare -A need=()
while IFS=$'\t' read -r repo base; do
    [ -n "$repo" ] || continue
    need["$repo|$base"]=$(( ${need["$repo|$base"]:-0} + 1 ))
done < <(awk -F'\t' 'NR>1{print $1"\t"$5}' /data/mori-p4/logs/pr-open-summary.tsv)

printf 'repo\tbranch\texists\tcommits_not_in_main\tcommits_main_lacks\tbranch_state\tmerged_into_main\tchained_prs\n' > "$out"

unknown=0
while IFS=$'\t' read -r repo branch; do
    enc=$(urlenc "$branch")
    err=$(gh api "repos/Morii-OS/$repo/branches/$enc" --jq '.commit.sha' 2>&1 >/dev/null)
    if [ -n "$err" ]; then
        case "$err" in
            *"404"*) printf '%s\t%s\tno\t?\t?\tmissing\tno\t%s\n' "$repo" "$branch" "${need[$repo|$branch]:-0}" >> "$out"
                     echo "  $repo $branch: branch not found" >&2 ;;
            *)       printf '%s\t%s\tunknown\t?\t?\tapi_failure\tno\t%s\n' "$repo" "$branch" "${need[$repo|$branch]:-0}" >> "$out"
                     echo "  $repo $branch: API FAILURE, not a missing branch: ${err%%$'\n'*}" >&2
                     unknown=$((unknown + 1)) ;;
        esac
        continue
    fi
    up=$(compare "$repo" main "$enc")            # commits the branch has that main does not
    down=$(compare "$repo" "$enc" main)          # commits main has that the branch does not
    notin=${up%%	*}; state=${up##*	}
    lacks=${down%%	*}
    if [ -z "$state" ]; then
        printf '%s\t%s\tyes\t?\t?\tapi_failure\tno\t%s\n' "$repo" "$branch" "${need[$repo|$branch]:-0}" >> "$out"
        echo "  $repo $branch: compare failed" >&2; unknown=$((unknown + 1)); continue
    fi
    [ -n "$lacks" ] || lacks='?'
    merged=no; case "$state" in behind|identical) merged=yes;; esac
    printf '%s\t%s\tyes\t%s\t%s\t%s\t%s\t%s\n' "$repo" "$branch" "${notin:-?}" "${lacks}" "${state}" "$merged" \
        "${need[$repo|$branch]:-0}" >> "$out"
    echo "  $repo $branch: not_in_main=${notin:-?} main_extra=${lacks} state=${state} merged=$merged prs=${need[$repo|$branch]:-0}" >&2
done < <(awk -F'\t' 'NR>1{print $1"\t"$2}' "$pairs" | sort -u)

echo "wrote $out ($(( $(wc -l < "$out") - 1 )) rows, $unknown api failures)" >&2
[ "$unknown" -eq 0 ] || exit 1
