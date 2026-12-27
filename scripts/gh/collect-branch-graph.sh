#!/usr/bin/env bash
# Records, per repository, where the identity branches actually sit relative to main.
#
# The open pull requests are stacked: <repo>/mori/identity-independence targets
# mori/readme-identity, which targets mori/ci-owns-build, which targets main in two repositories and
# was merged in the others. Whether merging a stacked PR actually changes `main` therefore depends on
# commits, not on the PR's own status - a branch that was merged once and then written to again looks
# "merged" in the PR list and is not merged in the branch graph. This reads the graph.
#
#   collect-branch-graph.sh OUT.tsv
set -Eeuo pipefail

out=${1:?usage: collect-branch-graph.sh OUT.tsv}
printf 'repo\tbranch\tmain_sha\tbranch_sha\tahead\tbehind\tstate\n' > "$out"

repos=$(cut -f1 /data/mori-p4/logs/pr-open-list.tsv | sort -u)
for repo in $repos; do
  main_sha=$(gh api "repos/Morii-OS/$repo/commits/main" --jq '.sha' 2>/dev/null || echo "")
  [[ -n $main_sha ]] || { echo "$repo: cannot read main" >&2; continue; }
  for branch in mori/ci-owns-build mori/readme-identity mori/identity-independence \
                mori/system-identity mori/branding mori/public-identity mori/session-branding \
                mori/os-release-compat mori/build-name-resolution mori/boot-splash \
                mori/packaging-identity mori/iso-identity mori/test-status \
                mori/phase4-package-identity mori/phase4-implementation; do
    cmp=$(gh api "repos/Morii-OS/$repo/compare/$main_sha...$branch" 2>/dev/null || echo "")
    if [[ -z $cmp ]]; then continue; fi
    jq -r --arg repo "$repo" --arg branch "$branch" --arg main "$main_sha" \
      '[$repo, $branch, $main, .head.sha, (.ahead_by|tostring), (.behind_by|tostring), .status] | @tsv' \
      <<<"$cmp" >> "$out" 2>/dev/null || true
  done
  echo "graphed $repo" >&2
done
echo "== branch graph in $out" >&2
