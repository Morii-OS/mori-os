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
token=${WRITE_TOKEN:-${MoriCL:-${GH_TOKEN:?set WRITE_TOKEN, MoriCL or GH_TOKEN}}}
# Which token can write matters: a fine-grained token with Contents but not Issues reads every pull
# request and then fails the POST with 403 "Resource not accessible by personal access token".

if [[ $apply != 1 ]]; then
  echo "== dry run: APPLY=1 to post and close"
fi

repo="" number="" body="" count=0 failed=0 done=0
post() {
  local body=$1
  # Two accepted shapes: a commit-superseded close and a content-superseded close (the content landed
  # through a different pull request, so the diff adds nothing even though the branch is ahead of main).
  case "$body" in
    *"Closing as **superseded**"*|*"Closing as **content-superseded**"*) ;;
    *)
      echo "  refusing $repo#$number: body is not a triage close comment" >&2
      return 0 ;;
  esac
  count=$((count + 1))
  if [[ $apply != 1 ]]; then
    echo "  would close $repo#$number (${#body} bytes)"
    return 0
  fi
  local json code bodyfile
  bodyfile=$(mktemp)
  json=$(python3 -c 'import json,sys; print(json.dumps({"body": sys.stdin.read()}))' <<<"$body")
  # The two calls are checked, and a checked call that fails is a failure of this script. Reporting a
  # close that GitHub refused is worse than not reporting: the inventory would then list a pull request
  # as closed that is still open. The response body goes to a file, because piping it through a status
  # suffix is how a URL gets parsed out of JSON that is no longer valid JSON.
  code=$(curl -sS -X POST -o "$bodyfile" -w '%{http_code}' -H "Authorization: Bearer $token" \
        -H "Accept: application/vnd.github+json" \
        "https://api.github.com/repos/Morii-OS/$repo/issues/$number/comments" -d "$json") || code=000
  if [[ $code != 2* ]]; then
    echo "  FAILED $repo#$number comment: HTTP $code $(head -c 200 "$bodyfile")" >&2
    rm -f "$bodyfile"; failed=$((failed + 1)); return 0
  fi
  echo "  commented $(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("html_url"))' "$bodyfile" 2>/dev/null)"
  rm -f "$bodyfile"
  bodyfile=$(mktemp)
  code=$(curl -sS -X PATCH -o "$bodyfile" -w '%{http_code}' -H "Authorization: Bearer $token" \
        -H "Accept: application/vnd.github+json" \
        "https://api.github.com/repos/Morii-OS/$repo/issues/$number" -d '{"state":"closed"}') || code=000
  if [[ $code != 2* ]]; then
    echo "  FAILED $repo#$number close: HTTP $code $(head -c 200 "$bodyfile")" >&2
    rm -f "$bodyfile"; failed=$((failed + 1)); return 0
  fi
  rm -f "$bodyfile"
  echo "  closed $repo#$number"
  done=$((done + 1))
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
if [[ $apply == 1 ]]; then
  echo "== $done of $count pull requests closed, $failed failed"
  [ "$failed" -eq 0 ] || exit 1
else
  echo "== $count pull requests considered"
fi
