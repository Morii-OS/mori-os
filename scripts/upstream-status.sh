#!/usr/bin/env bash
# Reports what Mori carries from the Cutefish project and what upstream has since.
#
# Mori is a derivative work, so a release has to answer three questions from
# evidence rather than memory:
#
#   * where did Mori branch from upstream, and is that point still reachable;
#   * which upstream commits have been taken since, and by which Mori commit;
#   * which upstream commits have been looked at and deliberately left out.
#
# The first two come from git alone: a port is taken with `git cherry-pick -x`,
# which writes the upstream object id into the Mori commit message, so the pairing
# survives a rename, a rebase and a squash of the branch around it. The third is a
# decision no tool can make; it is written in docs/UPSTREAM-TRACKING.md, and this
# script reads that document back, which is what makes the record load-bearing:
# an upstream commit named there is "declined", one named nowhere is "unreviewed".
#
# It reads no configuration and no environment variable, and by default it does not
# fetch. Fetch first - `git -C <checkout> fetch upstream --tags --prune` - so a
# report is made against what the operator chose to bring in, and a hung network
# cannot be mistaken for an upstream that is up to date. --fetch does the fetch
# here instead and says so per checkout.
#
# Usage: scripts/upstream-status.sh [--fetch] [--limit N] [workspace-dir]
set -Eeuo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
workspace="$(dirname "$here")"
record="$here/docs/UPSTREAM-TRACKING.md"
fetch=false
limit=25

while [[ $# -gt 0 ]]; do
  case "$1" in
    --fetch) fetch=true ;;
    --limit) shift; limit="${1:?--limit wants a number}" ;;
    *) workspace="$(cd "$1" && pwd)" ;;
  esac
  shift
done

# The object ids the tracking document names. A declined commit is one a person
# recorded a reason for; the reason is read where it is written, not here.
if [[ -f "$record" ]]; then
  mapfile -t decided < <(grep -oE '\b[0-9a-f]{40}\b' "$record" | sort -u)
else
  echo "note: $record does not exist, so nothing can be reported as declined" >&2
  decided=()
fi

# Every upstream object id a Mori revision names as a port, as full object ids.
ported_ids() {
  git -C "$1" log --format='%B' "$2" |
    sed -n 's/.*cherry picked from commit \([0-9a-f]\{7,40\}\)).*/\1/p' |
    while read -r sha; do
      git -C "$1" rev-parse -q --verify "$sha^{commit}" 2>/dev/null || printf '%s\n' "$sha"
    done | sort -u
}

decided_has() {
  local sha="$1" one
  for one in "${decided[@]:-}"; do
    [[ -n "$one" && "$sha" == "$one"* ]] && return 0
  done
  return 1
}

checked=0
behind_total=0
problems=0

uncovered=()
for dir in "$workspace"/*/; do
  name="$(basename "$dir")"
  git -C "$dir" rev-parse --git-dir >/dev/null 2>&1 || continue
  url="$(git -C "$dir" remote get-url upstream 2>/dev/null)" || url=""
  if [[ -z "$url" ]]; then
    uncovered+=("$name")
    continue
  fi
  if ! git -C "$dir" rev-parse --verify --quiet upstream/main >/dev/null; then
    uncovered+=("$name (remote $url, upstream/main never fetched)")
    continue
  fi
  git -C "$dir" rev-parse --verify --quiet main >/dev/null || {
    echo "$name: no main branch to report"
    continue
  }

  if [[ "$fetch" == true ]] && ! git -C "$dir" fetch --quiet upstream --tags --prune; then
    echo "FAIL $name: fetch from $url failed; what follows is from stale refs"
    problems=$((problems + 1))
  fi

  base="$(git -C "$dir" merge-base main upstream/main 2>/dev/null)" || base=""
  if [[ -z "$base" ]]; then
    echo "FAIL $name: main and upstream/main share no history"
    problems=$((problems + 1))
    continue
  fi

  ours="$(git -C "$dir" rev-list --count "$base..main")"
  theirs="$(git -C "$dir" rev-list --count "$base..upstream/main")"
  checked=$((checked + 1))
  behind_total=$((behind_total + theirs))
  printf '%s: %s\n' "$name" "$url"
  printf '  base %s (%s)  Mori +%s  upstream +%s\n' \
    "${base:0:12}" "$(git -C "$dir" log -1 --format=%ad --date=short "$base")" "$ours" "$theirs"

  # A port whose upstream object has gone - a force-push, or a commit taken from a
  # branch later deleted - can no longer be checked against upstream, which is the
  # whole reason the id is written down. Mori's own commits are checked too, so a
  # mistaken object id in a record fails here rather than quietly matching nothing.
  while read -r sha; do
    [[ -n "$sha" ]] || continue
    git -C "$dir" cat-file -e "$sha^{commit}" 2>/dev/null \
      || { echo "  FAIL ports $sha, which this checkout cannot resolve"; problems=$((problems + 1)); }
  done < <(
    ported_ids "$dir" main
    for ref in $(git -C "$dir" for-each-ref --format='%(refname:short)' refs/heads); do
      [[ "$ref" == main || "$ref" == master ]] && continue
      ported_ids "$dir" "$ref"
    done
  )

  unset merged pending branches || true
  declare -A merged=() pending=()
  mapfile -t ported < <(ported_ids "$dir" main)
  for one in "${ported[@]:-}"; do
    [[ -n "$one" ]] && merged["$one"]=1
  done
  # Mori work branches, so a port that has been taken but not merged yet is
  # reported as waiting rather than as a commit nobody has looked at.
  mapfile -t branches < <(git -C "$dir" for-each-ref --format='%(refname:short)' refs/heads \
    | grep -v -x -e main -e master || true)
  for ref in "${branches[@]:-}"; do
    [[ -n "$ref" ]] || continue
    while read -r one; do
      [[ -n "$one" ]] && pending["$ref"]="${pending[$ref]-} $one"
    done < <(ported_ids "$dir" "$ref")
  done
  merged_count=0
  pending_count=0
  declined_count=0
  unreviewed=0
  listed=0
  while read -r sha subject; do
    [[ -n "$sha" ]] || continue
    state="unreviewed"
    where=""
    if [[ -n "${merged[$sha]-}" ]]; then
      state="merged"
    else
      for ref in "${branches[@]:-}"; do
        if [[ -n "$ref" && " ${pending[$ref]-} " == *" $sha "* ]]; then
          state="pending"
          where=" on $ref"
          break
        fi
      done
      if [[ "$state" == "unreviewed" ]] && decided_has "$sha"; then
        state="declined"
      fi
    fi
    case "$state" in
      merged) merged_count=$((merged_count + 1)) ;;
      pending) pending_count=$((pending_count + 1)) ;;
      declined) declined_count=$((declined_count + 1)) ;;
      *) unreviewed=$((unreviewed + 1)) ;;
    esac
    listed=$((listed + 1))
    if ((listed <= limit)); then
      printf '  %-9s %s %s%s\n' "$state" "${sha:0:12}" "$subject" "$where"
    fi
  done < <(git -C "$dir" log --format='%H %s' --reverse "$base..upstream/main")
  if ((theirs > limit)); then
    printf '  ... %s upstream commit(s) past the first %s\n' "$((theirs - limit))" "$limit"
  fi
  printf '  of %s upstream commit(s): %s merged, %s on a Mori branch, %s declined, %s not yet looked at\n' \
    "$theirs" "$merged_count" "$pending_count" "$declined_count" "$unreviewed"
done

if ((${#uncovered[@]})); then
  echo
  echo "${#uncovered[@]} checkout(s) are not covered, because no upstream remote or no fetched"
  echo "upstream/main is readable in them: ${uncovered[*]}"
  echo "Add the remote and fetch before trusting the counts above:"
  echo "  git -C <checkout> remote add upstream https://github.com/cutefishos/<project>.git"
  echo "  git -C <checkout> fetch --filter=blob:none --no-tags upstream main"
fi

if ((checked == 0)); then
  echo "FAIL no checkout under $workspace has an upstream remote" >&2
  exit 1
fi

echo "$checked checkouts with an upstream remote; $behind_total upstream commit(s) beyond Mori's base."
if ((problems)); then
  echo "$problems problem(s)." >&2
  exit 1
fi
