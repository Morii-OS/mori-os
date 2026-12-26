#!/usr/bin/env bash
# Builds the organization-wide PR inventory behind mori-os/PR-TRIAGE.md.
#
# One JSON object per open pull request, assembled from what GitHub actually says rather than from
# what the local branches look like: mergeability, the check rollup for the current head commit, the
# last review, and the changed-file list used to tell a documentation-only PR from a code PR.
#
#   collect-pr-inventory.sh LIST.tsv OUT.jsonl
#
# LIST.tsv is "<repo>\t<number>" per line.
set -Eeuo pipefail

list=${1:?usage: collect-pr-inventory.sh LIST.tsv OUT.jsonl}
out=${2:?usage: collect-pr-inventory.sh LIST.tsv OUT.jsonl}
: > "$out"

# gh's --jq prints an empty string for a value jq itself renders as null, and an empty string is not
# valid JSON for --argjson: the first run of this script died on mori-os#19, which has no reviews.
# Every collected value is therefore parsed before it is handed on, and a blank falls back.
json_or() { # value fallback
  local value=${1:-} fallback=$2
  if [[ -n $value ]] && jq -e . >/dev/null 2>&1 <<<"$value"; then printf '%s' "$value"; else printf '%s' "$fallback"; fi
}

while read -r repo number; do
  [[ -n ${repo:-} && -n ${number:-} ]] || continue
  pr=$(gh api "repos/Morii-OS/$repo/pulls/$number" 2>/dev/null || echo '{}')
  pr=$(json_or "$pr" '{}')
  sha=$(jq -r '.head.sha // ""' <<<"$pr")
  checks=$(gh api "repos/Morii-OS/$repo/commits/$sha/check-runs?per_page=100" \
             --jq '[.check_runs[]? | {name, status, conclusion}]' 2>/dev/null || echo '[]')
  checks=$(json_or "$checks" '[]')
  status=$(gh api "repos/Morii-OS/$repo/commits/$sha/status" \
             --jq '{context: .statuses[0].context, state: .combined.status, contexts: [.statuses[]?.state]}' 2>/dev/null || echo '{}')
  status=$(json_or "$status" '{}')
  reviews=$(gh api "repos/Morii-OS/$repo/pulls/$number/reviews?per_page=100" \
             --jq '[.[] | {user: .user.login, state: .state, submitted: .submitted_at}] | sort_by(.submitted)' 2>/dev/null || echo '[]')
  reviews=$(json_or "$reviews" '[]')
  files=$(gh api "repos/Morii-OS/$repo/pulls/$number/files?per_page=100" \
            --jq '[.[] | .filename]' 2>/dev/null || echo '[]')
  files=$(json_or "$files" '[]')
  jq -cn \
    --arg repo "$repo" --argjson pr "$pr" --argjson checks "$checks" \
    --argjson status "$status" --argjson reviews "$reviews" --argjson files "$files" '
    {
      repo: $repo,
      number: $pr.number,
      title: $pr.title,
      head: $pr.head.ref,
      base: $pr.base.ref,
      sha: $pr.head.sha,
      draft: $pr.draft,
      created: $pr.created_at,
      updated: $pr.updated_at,
      mergeable: $pr.mergeable,
      mergeable_state: $pr.mergeable_state,
      commits: $pr.commits,
      changed_files: $pr.changed_files,
      additions: $pr.additions,
      deletions: $pr.deletions,
      merge_commit_sha: $pr.merge_commit_sha,
      checks: $checks,
      status: $status,
      reviews: $reviews,
      files: $files
    }' >> "$out"
  echo "collected $repo#$number" >&2
done < "$list"
echo "== $(wc -l < "$out") pull requests inventoried" >&2
