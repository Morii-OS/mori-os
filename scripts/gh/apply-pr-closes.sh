#!/usr/bin/env bash
# Posts a prepared close-as-superseded comment and closes the pull request it belongs to.
#
#   apply-pr-closes.sh COMMENTS.md            # dry run: what would be posted
#   APPLY=1 apply-pr-closes.sh COMMENTS.md    # actually posts and closes
#
# COMMENTS.md is the output of pr-superseded-comment.py: a body per pull request, each preceded by
# "=== repo#number". Nothing is decided here - this only carries out what was already measured and
# written, and it refuses to act on a body that does not look like a triage comment, so a truncated
# or hand-broken file cannot close anything.
#
# Why closing rather than merging is the safe direction for these: merging a pull request whose base
# branch is already fully merged into main advances a dead branch and lands nothing, while closing it
# costs nothing at all - the branch, its commits and its diff stay exactly where they are and can be
# reopened or re-sent later. No deletion is performed here, ever: not a branch, not a tag, not a
# comment, not a commit.
set -Eeuo pipefail

file=${1:?usage: apply-pr-closes.sh COMMENTS.md}
apply=${APPLY:-0}
token=${GH_TOKEN:?set GH_TOKEN}

if [[ $apply != 1 ]]; then
  echo "== dry run: APPLY=1 to post and close"
fi

repo="" number="" body="" count=0
post() {
  local body=$1
  if [[ $body != *"Closing as **superseded**"* ]]; then
    echo "  refusing $repo#$number: body is not a triage close comment" >&2
    return 0
  fi
  count=$((count + 1))
  if [[ $apply != 1 ]]; then
    echo "  would close $repo#$number (${#body} bytes)"
    return 0
  fi
  local json
  json=$(python3 -c 'import json,sys; print(json.dumps({"body": sys.stdin.read()}))' <<<"$body")
  curl -fsS -X POST -H "Authorization: Bearer $token" -H "Accept: application/vnd.github+json" \
    "https://api.github.com/repos/Morii-OS/$repo/issues/$number/comments" -d "$json" \
    | python3 -c "import json,sys; print('  commented', json.load(sys.stdin).get('html_url'))"
  curl -fsS -X PATCH -H "Authorization: Bearer $token" -H "Accept: application/vnd.github+json" \
    "https://api.github.com/repos/Morii-OS/$repo/issues/$number" -d '{"state":"closed"}' \
    | python3 -c "import json,sys; d=json.load(sys.stdin); print('  closed', d.get('state'), d.get('html_url'))"
}

while IFS= read -r line; do
  if [[ $line == "=== "* ]]; then
    [[ -n $body ]] && post "$body" || true
    body=""
    ref=${line#=== }; ref=${ref%% *}
    repo=${ref%%#*}; number=${ref##*#}
    continue
  fi
  body+="$line"$'\n'
done < "$file"
[[ -n $body && -n $repo ]] && post "$body" || true
echo "== $count pull requests $([[ $apply == 1 ]] && echo closed || echo considered)"
