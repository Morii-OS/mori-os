#!/usr/bin/env bash
# Second pass over the open PRs: is the work already in main, and what is this PR waiting on?
#
# The inventory (collect-pr-inventory.sh) records what GitHub says about the pull request itself.
# That is not enough to classify a chain. Most of the organization's open PRs were stacked on a
# sibling branch rather than on main, so "mergeable: clean" tells you nothing about whether the
# change is wanted, and "3 commits behind" can mean either that main moved or that the branch was
# cut before its own parent landed.
#
# The two numbers that do discriminate are `ahead` against main and `ahead` against the PR's own
# base:
#
#   ahead(main) == 0   every commit on this head is already in main, so merging adds nothing and
#                      the PR is superseded by whatever landed it - a fact, not an opinion.
#   ahead(base)  == 0  the base branch already contains the head, i.e. the PR is empty as posed.
#   behind(base) >  0  the base has moved past the head: the diff GitHub renders is a *revert* of
#                      those commits, which is exactly what killed mori-installer#6.
#
#   collect-pr-containment.sh LIST.tsv OUT.tsv
#
# LIST.tsv is "<repo>\t<number>" per line, the same file collect-pr-inventory.sh takes.
set -Eeuo pipefail

list=${1:?usage: collect-pr-containment.sh LIST.tsv OUT.tsv}
out=${2:?usage: collect-pr-containment.sh LIST.tsv OUT.tsv}

printf 'repo\tnumber\thead\tbase\tmain_sha\thead_sha\tahead_of_main\tbehind_main\tahead_of_base\tbehind_base\thas_main\thttp\n' > "$out"

while read -r repo number; do
  [[ -n ${repo:-} && -n ${number:-} ]] || continue
  pr=$(gh api "repos/Morii-OS/$repo/pulls/$number" 2>/dev/null || echo '{}')
  head=$(jq -r '.head.ref // ""' <<<"$pr")
  base=$(jq -r '.base.ref // "main"' <<<"$pr")
  main_sha=$(gh api "repos/Morii-OS/$repo/commits/main" --jq '.sha' 2>/dev/null || echo "")
  head_sha=$(gh api "repos/Morii-OS/$repo/commits/$head" --jq '.sha' 2>/dev/null || echo "")

  cmp_main=$(gh api "repos/Morii-OS/$repo/compare/$base...$head" --jq '[.ahead_by, .behind_by] | @tsv' 2>/dev/null || printf 'err\terr')
  ab_main=${cmp_main%%$'\t'*}; bb_main=${cmp_main##*$'\t'}
  # ahead/behind against main itself, which is what "already merged" is measured on.
  to_main=$(gh api "repos/Morii-OS/$repo/compare/main...$head" --jq '[.ahead_by, .behind_by] | @tsv' 2>/dev/null || printf 'err\terr')
  ab2=${to_main%%$'\t'*}; bb2=${to_main##*$'\t'}

  [[ -n $main_sha ]] && has=yes || has=no
  http=$(curl -sS -o /dev/null -w '%{http_code}' -H "Authorization: Bearer ${GH_TOKEN:-}" \
            "https://api.github.com/repos/Morii-OS/$repo/compare/main...$head" || echo "000")

  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
    "$repo" "$number" "$head" "$base" "${main_sha:0:9}" "${head_sha:0:9}" "$ab2" "$bb2" "$ab_main" "$bb_main" "$has" "$http" >> "$out"
  echo "measured $repo#$number head=$head ahead_of_main=$ab2" >&2
done < "$list"
echo "== $(($(wc -l < "$out") - 1)) pull requests measured" >&2
