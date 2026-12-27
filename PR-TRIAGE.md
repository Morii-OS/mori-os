# Phase 4 — pull request triage, organisation-wide

Measured on `https://github.com/Morii-OS`, 2026-12-26, from the cloud sandbox. 30 repositories, all
with `main` as the default branch.

**This is an inventory with a recommended action per pull request, and it records the actions this
phase actually took.** It does not merge anything to reduce a count, and it deletes nothing: no branch,
no tag, no comment, no commit, no repository.

## 1. The counts

| | number |
|---|---|
| Repositories in the organisation | 30 |
| Pull requests open when the inventory was taken (22:22 UTC) | **39** |
| Closed during this triage cycle | **1** (`mori-core#1`, content-superseded) |
| Open at the end of this cycle | **38** |
| Merged, all of them 2026-12-26 | **89** |
| Closed without merging (23 earlier this cycle + 1 now) | **24** |

Of the 39 open pull requests: 0 drafts, **no review on any of them**, 28 with passing checks, 2 with a
failing check (`mori-clock#3`, `mori-packaging#2`), 9 with no check run at all, and 4 that do not merge
cleanly (`mori-compositor#1`, `mori-installer#1`, `mori-settings#1`, `mori-packaging#2`).

## 2. How each column was measured, and the control that proves the measurement

Four collectors, all in `scripts/gh/`, all read-only except `apply-pr-closes.sh`:

| Command | Output | What it answers |
|---|---|---|
| `collect-pr-inventory.sh` | `logs/pr-inventory-3.jsonl` (39 rows) | state, branches, head sha, files, additions, checks, reviews |
| `collect-pr-containment.sh` | `logs/pr-containment-3.tsv` (39 rows) | is the head commit already in `main`, and in its own base branch |
| `pr-content-overlap.py LIST OUT` | `logs/pr-content-overlap-base.tsv` (39 rows) | of the lines this pull request *adds*, how many are already in its base branch verbatim |
| `pr-base-branch-state.sh PAIRS OUT` | `logs/pr-base-branch-state.tsv` (38 rows) | does the branch a pull request merges *into* still exist, and is that branch merged into `main` |
| `branch-content-overlap.py PAIRS OUT` | `logs/pr-branch-content-main.tsv` (38 rows) | does that base branch contain anything `main` has not already landed |

Commit containment is not enough. Every one of the 39 open pull requests has at least one commit `main`
does not have, so Git reports all 39 as live. Content containment is what decides a stale chain, and it
found one: `mori-core#1` adds 2 lines and both are already on `main` verbatim, so merging it would land
nothing even though its branch is 1 commit ahead.

**Controls run on the measurements** (each check is shown to fail when the answer is known):

- `branch-content-overlap.py` on `mori-os mori/phase4-implementation` → 35 files, 5270 added lines,
  0 already on `main`, verdict `new`: correct, nothing of Phase 4 is on `main`. On `mori-os main` and on
  `mori-computer-use mori/readme-identity` → 0 commits, verdict `empty`: correct, those have nothing to
  land. Run without a token → every row `unreadable`, exit code 1 — it does not invent verdicts.
- `pr-base-branch-state.sh` on `mori-os main` → `identical`, merged. On `mori-os mori/phase4-implementation`
  → 26 commits not in `main`, `merged_into_main=no`, matching `pr-containment-3.tsv` for `mori-os#19`
  independently. Run without a token → `exists=unknown`, `branch_state=api_failure`, exit code 1: an
  authentication failure can never be read as "the base branches were deleted".
- `apply-pr-closes.sh` refuses a body that does not read like a triage close comment (control file with a
  plain body: `refusing mori-x#9: body is not a triage close comment`), and a refused or failed HTTP call
  is reported as a failure with exit code 1 rather than as a close. This mattered: the first real run
  posted nothing (`403 Resource not accessible by personal access token`) while the old version of the
  script printed `1 pull requests closed`. The script now checks both status codes, and the same run
  under the same 403 reports `0 of 1 pull requests closed, 1 failed`.

## 3. The finding that decides most of the actions: 28 pull requests point at branches that never got a pull request

22 of the 39 open pull requests target `mori/readme-identity`, and 6 more target other sibling branches.
Only 11 target `main`. A pull request that merges into a branch does not put anything on the default
branch, so the whole question is what state those base branches are in:

| Repository | Base branch | Exists | Commits not in `main` | `main` has, branch lacks | Branch state | Merged into `main` | Content vs `main` | Open PRs based on it |
|---|---|---|---|---|---|---|---|---|
| `mori-calculator` | `mori/readme-identity` | yes | 1 | 3 | diverged | **no** | landed (100.0%) | 0 |
| `mori-calendar` | `mori/readme-identity` | yes | 1 | 3 | diverged | **no** | landed (100.0%) | 1 |
| `mori-clock` | `mori/readme-identity` | yes | 1 | 3 | diverged | **no** | landed (100.0%) | 1 |
| `mori-compositor` | `mori/readme-identity` | yes | 1 | 11 | diverged | **no** | new (10.5%) | 1 |
| `mori-core` | `mori/readme-identity` | yes | 1 | 8 | diverged | **no** | landed (100.0%) | 1 |
| `mori-disk-utility` | `mori/readme-identity` | yes | 1 | 3 | diverged | **no** | landed (100.0%) | 1 |
| `mori-display-manager` | `mori/readme-identity` | yes | 1 | 5 | diverged | **no** | landed (100.0%) | 1 |
| `mori-files` | `mori/readme-identity` | yes | 1 | 3 | diverged | **no** | landed (100.0%) | 1 |
| `mori-framework` | `mori/readme-identity` | yes | 1 | 3 | diverged | **no** | landed (100.0%) | 1 |
| `mori-icon-theme` | `mori/readme-identity` | yes | 1 | 3 | diverged | **no** | landed (100.0%) | 1 |
| `mori-installer` | `mori/readme-identity` | yes | 1 | 8 | diverged | **no** | partial (94.7%) | 1 |
| `mori-packaging` | `mori/boot-splash` | yes | 9 | 4 | diverged | **no** | new (10.9%) | 1 |
| `mori-packaging` | `mori/build-name-resolution` | yes | 8 | 4 | diverged | **no** | new (11.4%) | 1 |
| `mori-packaging` | `mori/identity-independence` | yes | 26 | 4 | diverged | **no** | new (8.5%) | 1 |
| `mori-packaging` | `mori/iso-identity` | yes | 21 | 4 | diverged | **no** | new (7.1%) | 1 |
| `mori-packaging` | `mori/packaging-identity` | yes | 11 | 4 | diverged | **no** | new (5.6%) | 1 |
| `mori-packaging` | `mori/readme-identity` | yes | 22 | 4 | diverged | **no** | new (8.2%) | 1 |
| `mori-packaging` | `mori/test-status` | yes | 23 | 4 | diverged | **no** | new (7.7%) | 1 |
| `mori-preview` | `mori/readme-identity` | yes | 1 | 3 | diverged | **no** | landed (100.0%) | 1 |
| `mori-settings` | `mori/readme-identity` | yes | 1 | 8 | diverged | **no** | landed (100.0%) | 1 |
| `mori-system-monitor` | `mori/readme-identity` | yes | 1 | 3 | diverged | **no** | landed (100.0%) | 1 |
| `mori-terminal` | `mori/readme-identity` | yes | 1 | 5 | diverged | **no** | landed (100.0%) | 1 |
| `mori-text-editor` | `mori/readme-identity` | yes | 1 | 3 | diverged | **no** | landed (100.0%) | 1 |
| `mori-toolkit` | `mori/readme-identity` | yes | 1 | 7 | diverged | **no** | landed (100.0%) | 1 |
| `mori-video-player` | `mori/readme-identity` | yes | 1 | 3 | diverged | **no** | landed (100.0%) | 1 |
| `mori-xdg-desktop-portal` | `mori/readme-identity` | yes | 1 | 5 | diverged | **no** | partial (94.7%) | 1 |
| `mori-computer-use` | `mori/readme-identity` | yes | 0 | 3 | behind | **yes** | empty (0.0%) | 1 |
| `mori-webkit` | `mori/readme-identity` | yes | 0 | 3 | behind | **yes** | empty (0.0%) | 1 |


**Read the two tables together and the shape of the mess is clear.** `mori/readme-identity` is the target
of 22 open pull requests. Of those 22 branch instances: 16 hold a README commit that is **already on
`main`, verbatim** (100% coverage), 2 are nearly on `main` (94.7%, one line differs: `mori-installer`,
`mori-xdg-desktop-portal`), 2 hold nothing `main` lacks at all (`mori-computer-use`, `mori-webkit`,
already merged), and 2 genuinely differ from `main` (`mori-compositor`, 10.5% overlap — a different
wording; and `mori-packaging`, 8.2% over 22 commits). Meanwhile **no open pull request points at
`mori/readme-identity` as its head**: the branch is a base for 22 pull requests and the child of nobody.
In `mori-packaging` the pattern is worse: seven sibling branches — `readme-identity`, `test-status`,
`iso-identity`, `packaging-identity`, `boot-splash`, `build-name-resolution`, `identity-independence` —
8 to 26 commits each away from `main`, chained one into the next, and the only pull request that starts
from the bottom of that chain (`mori-packaging#2`, base `main`) is the one whose check is red and which
does not merge cleanly.

So: **18 open pull requests sit on a base branch that is not merged into `main` but whose content `main`
already has**; their merge would advance a dead branch. **2 sit on a base branch already merged**
(`mori-computer-use#2`, `mori-webkit#2`). **8 sit on a base branch that genuinely holds unlanded work**
(the `mori-packaging` chain, plus `mori-compositor#4`, whose base has a different README than `main`).

That is the reason this cycle did not merge 22 identity pull requests that all show green checks. They
are not ready; they are pointed at the wrong branch.

## 4. Inventory of open pull requests

Status of every pull request that was open at inventory time. "Added lines already in base" is the
content measurement, not a mergeability guess; `new` means the pull request still delivers something its
base lacks. Review is `none` for all of them, so it is a column rather than a finding.

| PR | Title | Source -> target | Head | CI | Review | Merge state | Files | +/− | Added lines already in base | Base branch vs `main` | Category | Recommended action |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `mori-os#19` | Phase 4: implementation record, written as the work runs | `mori/phase4-implementation` -> `main` | `eecc25c` | success | none | clean | 35 | +6270/−0 | 0.0% (new) | target is `main` | Phase 4 record | hold until Phase 4 acceptance, then merge |
| `mori-calculator#3` | Say Mori where the software still introduces itself as Cutefish | `mori/identity-independence` -> `mori/readme-identity` | `0596454` | success | none | clean | 27 | +50/−26 | 0.0% (new) | `mori/readme-identity`: diverged, 1 commit(s) not in `main`, content landed | Identity wave 2 | retarget base to `main`: its base branch carries nothing `main` has not already landed |
| `mori-calendar#3` | Say Mori where the software still introduces itself as Cutefish | `mori/identity-independence` -> `mori/readme-identity` | `c6625b6` | success | none | clean | 27 | +50/−26 | 0.0% (new) | `mori/readme-identity`: diverged, 1 commit(s) not in `main`, content landed | Identity wave 2 | retarget base to `main`: its base branch carries nothing `main` has not already landed |
| `mori-clock#3` | Say Mori where the software still introduces itself as Cutefish | `mori/identity-independence` -> `mori/readme-identity` | `9c773bb` | failure | none | unstable | 27 | +50/−26 | 0.0% (new) | `mori/readme-identity`: diverged, 1 commit(s) not in `main`, content landed | Identity wave 2 | first, its check is red. Then retarget base to `main`: its base branch carries nothing `main` has not already landed |
| `mori-compositor#4` | Say Mori where the software still introduces itself as Cutefish | `mori/identity-independence` -> `mori/readme-identity` | `cce47f6` | success | none | clean | 40 | +65/−43 | 0.0% (new) | `mori/readme-identity`: diverged, 1 commit(s) not in `main`, content new | Identity wave 2 | merge the branch below it first, or retarget to `main` and re-apply |
| `mori-computer-use#2` | Say Mori where the software still introduces itself as Cutefish | `mori/identity-independence` -> `mori/readme-identity` | `c89b978` | no-checks | none | clean | 3 | +7/−3 | 0.0% (new) | `mori/readme-identity`: behind, 0 commit(s) not in `main`, content empty | Identity wave 2 | retarget base to `main` (the branch is spent), then owner review |
| `mori-core#4` | Say Mori where the software still introduces itself as Cutefish | `mori/identity-independence` -> `mori/readme-identity` | `ede32dd` | success | none | clean | 40 | +144/−140 | 0.0% (new) | `mori/readme-identity`: diverged, 1 commit(s) not in `main`, content landed | Identity wave 2 | retarget base to `main`: its base branch carries nothing `main` has not already landed |
| `mori-disk-utility#3` | Say Mori where the software still introduces itself as Cutefish | `mori/identity-independence` -> `mori/readme-identity` | `7d8cd0d` | success | none | clean | 27 | +48/−26 | 0.0% (new) | `mori/readme-identity`: diverged, 1 commit(s) not in `main`, content landed | Identity wave 2 | retarget base to `main`: its base branch carries nothing `main` has not already landed |
| `mori-display-manager#3` | Say Mori where the software still introduces itself as Cutefish | `mori/identity-independence` -> `mori/readme-identity` | `8aae477` | success | none | clean | 27 | +30/−26 | 0.0% (new) | `mori/readme-identity`: diverged, 1 commit(s) not in `main`, content landed | Identity wave 2 | retarget base to `main`: its base branch carries nothing `main` has not already landed |
| `mori-files#4` | Say Mori where the software still introduces itself as Cutefish | `mori/identity-independence` -> `mori/readme-identity` | `31d303c` | success | none | clean | 27 | +60/−26 | 4.0% (new) | `mori/readme-identity`: diverged, 1 commit(s) not in `main`, content landed | Identity wave 2 | retarget base to `main`: its base branch carries nothing `main` has not already landed |
| `mori-framework#4` | Say Mori where the software still introduces itself as Cutefish | `mori/identity-independence` -> `mori/readme-identity` | `e20cc9c` | success | none | clean | 28 | +186/−49 | 4.1% (new) | `mori/readme-identity`: diverged, 1 commit(s) not in `main`, content landed | Identity wave 2 | retarget base to `main`: its base branch carries nothing `main` has not already landed |
| `mori-icon-theme#3` | Say Mori where the software still introduces itself as Cutefish | `mori/identity-independence` -> `mori/readme-identity` | `27164ce` | success | none | clean | 2 | +5/−1 | 0.0% (new) | `mori/readme-identity`: diverged, 1 commit(s) not in `main`, content landed | Identity wave 2 | retarget base to `main`: its base branch carries nothing `main` has not already landed |
| `mori-installer#4` | Say Mori where the software still introduces itself as Cutefish | `mori/identity-independence` -> `mori/readme-identity` | `cccfe9a` | success | none | clean | 37 | +567/−563 | 0.0% (new) | `mori/readme-identity`: diverged, 1 commit(s) not in `main`, content partial | Identity wave 2 | retarget base to `main`: its base branch carries nothing `main` has not already landed |
| `mori-packaging#8` | Say Mori where the software still introduces itself as Cutefish | `mori/identity-independence` -> `mori/test-status` | `35b3f67` | no-checks | none | clean | 3 | +19/−2 | 0.0% (new) | `mori/test-status`: diverged, 23 commit(s) not in `main`, content new | Identity wave 2 | merge the branch below it first, or retarget to `main` and re-apply |
| `mori-preview#3` | Say Mori where the software still introduces itself as Cutefish | `mori/identity-independence` -> `mori/readme-identity` | `e6c5a5f` | success | none | clean | 26 | +29/−25 | 0.0% (new) | `mori/readme-identity`: diverged, 1 commit(s) not in `main`, content landed | Identity wave 2 | retarget base to `main`: its base branch carries nothing `main` has not already landed |
| `mori-settings#4` | Say Mori where the software still introduces itself as Cutefish | `mori/identity-independence` -> `mori/readme-identity` | `f2434af` | success | none | clean | 35 | +250/−222 | 0.0% (new) | `mori/readme-identity`: diverged, 1 commit(s) not in `main`, content landed | Identity wave 2 | retarget base to `main`: its base branch carries nothing `main` has not already landed |
| `mori-system-monitor#3` | Say Mori where the software still introduces itself as Cutefish | `mori/identity-independence` -> `mori/readme-identity` | `b253e02` | success | none | clean | 27 | +48/−26 | 0.0% (new) | `mori/readme-identity`: diverged, 1 commit(s) not in `main`, content landed | Identity wave 2 | retarget base to `main`: its base branch carries nothing `main` has not already landed |
| `mori-terminal#3` | Say Mori where the software still introduces itself as Cutefish | `mori/identity-independence` -> `mori/readme-identity` | `11def99` | success | none | clean | 28 | +49/−27 | 0.0% (new) | `mori/readme-identity`: diverged, 1 commit(s) not in `main`, content landed | Identity wave 2 | retarget base to `main`: its base branch carries nothing `main` has not already landed |
| `mori-text-editor#3` | Say Mori where the software still introduces itself as Cutefish | `mori/identity-independence` -> `mori/readme-identity` | `5342bfe` | success | none | clean | 27 | +50/−26 | 0.0% (new) | `mori/readme-identity`: diverged, 1 commit(s) not in `main`, content landed | Identity wave 2 | retarget base to `main`: its base branch carries nothing `main` has not already landed |
| `mori-toolkit#4` | Say Mori where the software still introduces itself as Cutefish | `mori/identity-independence` -> `mori/readme-identity` | `583ce85` | success | none | clean | 32 | +131/−37 | 2.5% (new) | `mori/readme-identity`: diverged, 1 commit(s) not in `main`, content landed | Identity wave 2 | retarget base to `main`: its base branch carries nothing `main` has not already landed |
| `mori-video-player#3` | Say Mori where the software still introduces itself as Cutefish | `mori/identity-independence` -> `mori/readme-identity` | `6827f70` | success | none | clean | 27 | +48/−26 | 0.0% (new) | `mori/readme-identity`: diverged, 1 commit(s) not in `main`, content landed | Identity wave 2 | retarget base to `main`: its base branch carries nothing `main` has not already landed |
| `mori-webkit#2` | Say Mori where the software still introduces itself as Cutefish | `mori/identity-independence` -> `mori/readme-identity` | `235ae17` | no-checks | none | clean | 2 | +5/−1 | 0.0% (new) | `mori/readme-identity`: behind, 0 commit(s) not in `main`, content empty | Identity wave 2 | retarget base to `main` (the branch is spent), then owner review |
| `mori-xdg-desktop-portal#3` | Say Mori where the software still introduces itself as Cutefish | `mori/identity-independence` -> `mori/readme-identity` | `672cf5a` | success | none | clean | 3 | +7/−3 | 0.0% (new) | `mori/readme-identity`: diverged, 1 commit(s) not in `main`, content partial | Identity wave 2 | retarget base to `main`: its base branch carries nothing `main` has not already landed |
| `mori-packaging#3` | Build a Mori boot splash and close the metapackage gap that failed CI | `mori/boot-splash` -> `mori/build-name-resolution` | `507b11f` | success | none | clean | 13 | +110/−114 | 2.0% (new) | `mori/build-name-resolution`: diverged, 8 commit(s) not in `main`, content new | Packaging chain | merge the branch below it first, or retarget to `main` and re-apply |
| `mori-packaging#4` | Complete the packaging licences and make the metadata say Mori | `mori/packaging-identity` -> `mori/boot-splash` | `2f1fff7` | success | none | clean | 39 | +613/−107 | 0.0% (new) | `mori/boot-splash`: diverged, 9 commit(s) not in `main`, content new | Packaging chain | merge the branch below it first, or retarget to `main` and re-apply |
| `mori-packaging#5` | Distribution identity: no Mori artifact installs, publishes or boots from an upstream host | `mori/iso-identity` -> `mori/packaging-identity` | `78c4618` | no-checks | none | clean | 22 | +291/−133 | 7.8% (new) | `mori/packaging-identity`: diverged, 11 commit(s) not in `main`, content new | Packaging chain | merge the branch below it first, or retarget to `main` and re-apply |
| `mori-packaging#6` | readme: Mori's packaging repository, and its own licence written as undecided | `mori/readme-identity` -> `mori/iso-identity` | `b0d236a` | no-checks | none | clean | 1 | +25/−5 | 0.0% (new) | `mori/iso-identity`: diverged, 21 commit(s) not in `main`, content new | Packaging chain | merge the branch below it first, or retarget to `main` and re-apply |
| `mori-packaging#7` | packaging: say in the job what the build tested, from the rules files | `mori/test-status` -> `mori/readme-identity` | `26d67b7` | success | none | clean | 2 | +142/−0 | 1.8% (new) | `mori/readme-identity`: diverged, 22 commit(s) not in `main`, content new | Packaging chain | merge the branch below it first, or retarget to `main` and re-apply |
| `mori-packaging#11` | Phase 4: package independence for the wave-1 rename | `mori/phase4-package-identity` -> `mori/identity-independence` | `581b75a` | no-checks | none | clean | 31 | +1096/−42 | 2.3% (new) | `mori/identity-independence`: diverged, 26 commit(s) not in `main`, content new | Packaging chain | merge the branch below it first, or retarget to `main` and re-apply |
| `mori-packaging#1` | Release the system as Mori OS in os-release | `mori/system-identity` -> `main` | `e799133` | no-checks | none | clean | 3 | +23/−9 | 0.0% (new) | target is `main` | Release identity | owner review (code change) |
| `mori-packaging#2` | Resolve renamed checkouts in the build, and keep CI on Morii-OS sources | `mori/build-name-resolution` -> `main` | `4b1af1c` | failure | none | dirty | 13 | +605/−111 | 11.4% (new) | target is `main` | Release identity | first, its check is red; it does not merge cleanly. Then owner review (code change) |
| `mori-compositor#1` | Brand the shell's own self-reporting as Mori OS | `mori/branding` -> `main` | `91c068e` | no-checks | none | dirty | 5 | +6/−6 | 16.7% (new) | target is `main` | Product branding | first, it does not merge cleanly. Then owner review (code change) |
| `mori-core#1` | Name the session Mori OS in the display manager | `mori/session-branding` -> `main` | `2ab121c` | success | none | clean | 1 | +2/−2 | 100.0% (landed) | target is `main` | Product branding | **closed 2026-12-26** as content-superseded |
| `mori-files#1` | Recognise ID=mori as this desktop's own system | `mori/os-release-compat` -> `main` | `6dd3356` | success | none | clean | 1 | +13/−1 | 22.2% (new) | target is `main` | Product branding | owner review (code change) |
| `mori-installer#1` | Brand the installer as Mori OS | `mori/branding` -> `main` | `3b743e9` | success | none | dirty | 11 | +32/−22 | 40.0% (partial) | target is `main` | Product branding | first, it does not merge cleanly. Then owner review (code change) |
| `mori-settings#1` | Brand the visible product name as Mori OS | `mori/branding` -> `main` | `514bc35` | no-checks | none | dirty | 7 | +11/−7 | 0.0% (new) | target is `main` | Product branding | first, it does not merge cleanly. Then owner review (code change) |
| `mori-framework#6` | Build: make the vendored fetch-pdfium.sh fetch verifiable | `mori/ci-owns-build` -> `main` | `6c5d958` | success | none | clean | 2 | +157/−24 | 4.9% (new) | target is `main` | CI ownership | owner review (code change) |
| `mori-toolkit#6` | Build: make the vendored fetch-skia.sh fetch verifiable | `mori/ci-owns-build` -> `main` | `c42b4d8` | success | none | clean | 2 | +84/−7 | 0.0% (new) | target is `main` | CI ownership | owner review (code change) |
| `mori-website#1` | Design: two appearances, a floating glass bar, and a boot clip that ends on the mark | `mori/website-premium` -> `main` | `67a6380` | success | none | clean | 21 | +1221/−468 | 13.8% (new) | target is `main` | Website | owner review (code change) |


## 5. The groups, and why each one gets that action

### 5.1 Identity wave 2 — 22 pull requests, head branch `mori/identity-independence`

`mori-calculator#3`, `mori-calendar#3`, `mori-clock#3`, `mori-compositor#4`, `mori-computer-use#2`,
`mori-core#4`, `mori-disk-utility#3`, `mori-display-manager#3`, `mori-files#4`, `mori-framework#4`,
`mori-icon-theme#3`, `mori-installer#4`, `mori-packaging#8`, `mori-preview#3`, `mori-settings#4`,
`mori-system-monitor#3`, `mori-terminal#3`, `mori-text-editor#3`, `mori-toolkit#4`,
`mori-video-player#3`, `mori-webkit#2`, `mori-xdg-desktop-portal#3`.

What they carry: the second pass of the naming work, where the software itself still says Cutefish -
`Name=`/`Comment=` in `.desktop` files, About dialogs, window titles, translated strings. Measured
per pull request: 2 to 40 changed files, +5 to +567 additions, 1 to 39 of them non-documentation files,
and **0.0% to 4.1% of their added lines already present in their base**, i.e. all 22 still deliver
something new. 21 of them target
`mori/readme-identity`; `mori-packaging#8` targets `mori/test-status`.

Why they were **not** merged in this cycle, even though 18 of 22 show green checks (1 failure, 3 with no check run, 21 clean and 1 unstable):

1. **Their target is not the default branch.** Merging `mori-calculator#3` into `mori/readme-identity`
   advances a branch that has no pull request of its own and that 16 repositories already proved to be
   spent - the README content it carries is on `main`. The rename would sit where no build reads it.
2. **These are code changes, not documentation.** The merge rule this phase works under allows merging a
   documentation-only pull request when it is accurate and its checks pass; none of these are
   documentation-only (non-documentation file counts 1 to 39 of the files touched). They have never been
   reviewed. Twenty-two unreviewed source changes merged across an organisation in one afternoon is the
   failure mode this phase is meant to avoid, not its deliverable.
3. `mori-clock#3` **fails its check**, and not because of its own diff: the same test
   (`Languages/FitTest.EveryPageWithContent/pl`) fails on `mori-clock` `main` at `b158f8b`. That is
   recorded in `PHASE4-VM-VALIDATION.md` / known issues, with the cause narrowed to
   `src/world/addcitydialog.cpp:110-118` (`right = 120` without `setElide`). A pull request is not merged
   with a required check red.
4. `mori-computer-use#2`, `mori-packaging#8`, `mori-webkit#2` have **no check run at all**, so there is no
   evidence they build.

What was done instead: the recommendation, with the measurement that supports it. For 18 of the 22 the
base branch holds nothing `main` lacks, so **retargeting the pull request at `main` loses nothing** and
makes the merge land where the built image reads it. Two (`mori-computer-use#2`, `mori-webkit#2`) can be
retargeted because their base is already merged. Two (`mori-compositor#4`, `mori-installer#4`) sit on a
base whose content differs from `main`, so either the base merges first or the change is re-sent against
`main`. Retargeting 22 pull requests is a bulk change to shared state, so it is listed as owner decision
1 rather than performed here.

### 5.2 The `mori-packaging` chain — 6 pull requests, seven branches

`#3` (`mori/boot-splash` -> `mori/build-name-resolution`), `#4` (`mori/packaging-identity` ->
`mori/boot-splash`), `#5` (`mori/iso-identity` -> `mori/packaging-identity`), `#6` (`mori/readme-identity`
-> `mori/iso-identity`), `#7` (`mori/test-status` -> `mori/readme-identity`), `#11`
(`mori/phase4-package-identity` -> `mori/identity-independence`).

The chain, bottom first: `main` <- `build-name-resolution` (#2) <- `boot-splash` (#3) <-
`packaging-identity` (#4) <- `iso-identity` (#5) <- `readme-identity` (#6) <- `test-status` (#7) <-
`identity-independence` (#8) <- `phase4-package-identity` (#11). Each branch is 8 to 26 commits from
`main` and none of them is merged, so **nothing in this repository reaches the shipped packages until the
whole chain is pulled in order**, and the entry point `mori-packaging#2` is the one pull request in the
organisation that is both red and unmergeable-as-is.

`#11` is the Phase 4 package-independence work (31 files, +1096/−42) and is held to the same rule as
`mori-os#19`: it is not merged before Phase 4 acceptance, because it changes the package identity that
the validated image was built with. Three commits on its branch exist only in the sandbox
(`2f47f3c`, `63b7212`, `e130907`; local head `e130907`, remote head `581b75a`), so the pull request on
GitHub does not yet show them - owner decision 2, because pushing changes what reviewers see.

`#6` is the only documentation-only pull request in the whole inventory (0 non-documentation files,
+25/−5 on one file) and would be mergeable under the rule - except that it targets `mori/iso-identity`,
which is not `main`. Its 6 unique README lines are why it stayed open in the earlier close sweep instead
of being closed as a duplicate.

### 5.3 Release identity — `mori-packaging#1`, `mori-packaging#2` (both against `main`)

`#1` "Release the system as Mori OS in os-release" (3 files, +23/−9, no check run, clean): the change the
validated image still lacks - `/etc/mori-release` is absent on the installed system and the getty banner
reads `Debian GNU/Linux 13 mori-vm`. Owner review.

`#2` "Resolve renamed checkouts in the build, and keep CI on Morii-OS sources" (13 files, +605/−111):
**its check is failing and it does not merge cleanly** (base `main` has moved on). It gates the other
seven `mori-packaging` pull requests, so it is the highest-value fix in the inventory. The known failures
behind it are `mori-packaging` CI run #10 (amd64 job cancelled from outside, arm64 `dh_missing`) and run
#11 (queued, no jobs created) - owner decision 3.

### 5.4 Product branding — `mori-compositor#1`, `mori-core#1`, `mori-files#1`, `mori-installer#1`, `mori-settings#1`

These five are the wave-1 branding pull requests, all against `main`. The content measurement shows what
happened while they sat open: **`mori-core#1` had already landed through merged `mori-core#6`/#7** (2 of 2
lines, verdict `landed`), `mori-installer#1` is 40.0% landed, `mori-compositor#1` 16.7%,
`mori-files#1` 22.2%, `mori-settings#1` 0.0%. Three of the five do not merge cleanly.

`mori-core#1` was closed as content-superseded with the measurement in the comment, including the proof
that the shipped image already says what that pull request wanted it to say - both
`/usr/share/wayland-sessions/cutefish-wayland.desktop` and `/usr/share/wayland-sessions/mori-wayland.desktop`
read out of image `20261226180943` carry `Name=Mori OS (Wayland)` and `DesktopNames=Mori;Cutefish;`.

The remaining four stay open: they still deliver unlanded lines, and the way to finish them is a rebase
onto `main` (the diff shrinks to what is left), not a merge of a stale branch.

### 5.5 CI ownership — `mori-toolkit#6`, `mori-framework#6` (against `main`)

"Build: make the vendored fetch-skia.sh / fetch-pdfium.sh fetch verifiable" - 2 files each, +84/−7 and
+157/−24, both clean, both with passing checks, content `new` (0.0% and 4.9% overlap). These are the two
pull requests that turn an unverified upstream download in a build script into a checked one, which is
what Gate C asks for. They are not documentation-only, so they are owner review, not a self-merge;
recommendation is to take them first, because everything else in the CI story depends on the fetch being
verifiable.

### 5.6 Website — `mori-website#1`

"Design: two appearances, a floating glass bar, and a boot clip that ends on the mark" (21 files,
+1221/−468, checks pass, clean, 1 commit ahead of `main`, 13.8% overlap). A design direction decision, not
an engineering gate: owner review. Until it is decided, `mori-website` `main` is the public description of
a product whose branding the same owner has already redirected elsewhere - which is also why
`mori-documentation`'s description is wrong (see the organisation section of `PHASE4-FINAL-REPORT.md`).

### 5.7 Phase 4 record — `mori-os#19`

`mori/phase4-implementation` -> `main`, head `eecc25c`, 35 files, +6270 additions, 0 deletions, checks
passing, mergeable and clean, 26 commits ahead of `main`, 0 behind, 0% of its added lines already in
`main` (5263 of them are in files `main` does not have at all). It is the implementation record of this
phase plus the VM and ISO harness in `scripts/`, and it is **held by rule**: not merged before Phase 4
acceptance, because it is the phase's own evidence and the image it describes must pass installation and
journey validation first. Its description carries the remaining acceptance criteria; see
`PHASE4-FINAL-REPORT.md`.

## 6. What this cycle actually did to the pull requests

| Action | Count | Detail |
|---|---|---|
| Merged | **0** | nothing met the rule "documentation-only, accurate, checks pass, no review concerns" against `main`. The only documentation-only pull request in the inventory (`mori-packaging#6`) does not target `main`. |
| Closed with a measured comment | **1** | `mori-core#1` -> https://github.com/Morii-OS/mori-core/pull/1#issuecomment-8105726684 |
| Descriptions updated | 1 | `mori-os#19` — the body was a 1,766-byte status note claiming "four of the ten" documents and that "nothing has booted a Mori image yet"; it now names the commits, the measured results, the bugs this cycle fixed, the findings it did not fix, and eight numbered acceptance items. After the final report landed, items 1–4 are done and **three remain open
(5, 6, 7)**: Gate E unclosed, `main`'s scheduled build red, and no image built from the merged state. **Still
open, deliberately: it is not merged** — the exact diff figures are stated once, in the pull request itself and
in `PHASE4-FINAL-REPORT.md` §6, and the body was rewritten a third time at the final head rather than left
describing an earlier one. |
| Branches pushed | 1 | `mori-os mori/phase4-implementation`: `eecc25c` → `1f0412c` and onward (commits: symlink-safe readers and the fortieth ISO assertion, the disabled-test scanner, the pull-request measurement tools, the static-analysis fixes, three documentation commits, the no-medium boot validation, the Phase 4 final report and the organisation inspection, and the commit that records this row), each pushed forward with the write token; no force-push, no history rewrite, nothing to `main` |
| Anything deleted | **0** | no repository, branch, tag, comment, commit or artifact. No history rewrite, no force-push. |

For the record, the earlier sweep in this same phase closed **23** pull requests as superseded - 21
`docs(readme): Mori first, and the provenance written down` (`mori/readme-identity` -> `mori/ci-owns-build`,
each closed after measuring that its README content is on `main` verbatim and that its base branch was
already spent) and 2 `docs: present … as a Mori OS project` (`mori/public-identity` -> `main`, which
reverted already-merged identity work because the branch was cut from a stale local `origin/main`). Every
one of them carries a comment with the measurement it was closed on; all 24 are in Appendix B.

## 7. What was deliberately not done, and why

- **No bulk merges.** 28 of the 39 open pull requests do not point at `main`. Merging them would have
  reduced the open count and landed nothing users can read.
- **No bulk retargeting of 22 pull requests** from `mori/readme-identity` to `main`, although the
  measurement shows it loses nothing. It changes the merge target of most of the organisation at once and
  is the owner's call, not a cleanup detail.
- **No close for age.** `mori-compositor#1`, `mori-installer#1`, `mori-settings#1` (2026-12-24) stay open
  because their content is unlanded: 0% to 40% overlap, and they need a rebase, not a close.
- **No merge of a red check.** `mori-clock#3`, `mori-packaging#2`.
- **No merge of `mori-os#19` or `mori-packaging#11`** before Phase 4 acceptance.
- **No package renames for appearance.** Renaming `cutefish-*` packages is the work of `mori-packaging#11`,
  measured and reported in `PHASE4-PACKAGING-INDEPENDENCE.md`, not a triage action.

## 8. Owner decisions this inventory is waiting on

1. **Retarget the 22 identity pull requests at `main`** (18 of them provably lose nothing; 2 need their
   base merged first; 2 are already on a merged base). Yes/no, and whether to do it for `mori-packaging#8`
   too, whose base is `mori/test-status`.
2. **`mori-packaging`: collapse the chain or merge it in order.** Seven branches, 8-26 commits each, one
   entry point. Either `#2 -> #3 -> #4 -> #5 -> #6 -> #7 -> #8 -> #11` in that order, or squash the chain
   into a pull request against `main`.
3. **`mori-packaging#2` is red and dirty** while it gates everything above it, and CI run #10 was cancelled
   from outside with arm64 `dh_missing`, run #11 queued with no jobs. Needs a decision on the runner setup.
4. **`mori-clock`'s failing test is on `main` too.** Until `src/world/addcitydialog.cpp:110-118` is fixed
   and the fix is shown in a VM, `mori-clock#3` cannot be merged under the "no required check red" rule.
5. **Three commits exist only in the sandbox**: `mori-packaging` `2f47f3c`, `63b7212`, `e130907` (local
   `e130907` vs remote `581b75a`) - push them into PR #11 or leave them.
6. **`mori-website#1` is a design decision**, not an engineering gate.
7. **No branch in this organisation is protected.** `repos/Morii-OS/<repo>/branches/main/protection` answers
   `403` with the read-only token and `404 "Branch not protected"` with the push token, for all 30 repositories
   (`/data/mori-p4/logs/org-protection.tsv`). With 89 merges having happened on 2026-12-26 alone and nothing
   between a push and `main`, the decision is whether to protect `main` - and if so whether required reviews,
   passing checks, or both, since 22 of the 38 open pull requests would then need their chain reordered.
8. **A read-only token is embedded in a clone's remote URL** (`packaging/debian/cutefish-desktop`
   origin). Rotate it; not printed here.

## 9. Appendix A - the 89 merged pull requests

All merged on 2026-12-26, across 29 repositories (`mori-os` 18, `mori-compositor` 5, `mori-toolkit`,
`mori-settings`, `mori-installer`, `mori-core` 4 each, `mori-xdg-desktop-portal`, `mori-terminal`,
`mori-framework`, `mori-display-manager`, `.github` 3 each, and 1-2 in the remaining 18).

| Repository | PR | Merged (UTC) | Source -> target | Title |
|---|---|---|---|---|
| `.github` | #1 | 2026-12-26 07:53:07 | `mori/profile-live-links` -> `main` | profile: repair the dead links on the organisation page |
| `.github` | #2 | 2026-12-26 08:00:40 | `mori/profile-current` -> `main` | profile: describe the organisation as it now is |
| `.github` | #3 | 2026-12-26 08:48:38 | `mori/identity-status` -> `main` | State the development status where the identity check reads it |
| `mori-boot-theme` | #1 | 2026-12-26 07:52:53 | `mori/readme-status` -> `main` | docs: state the repository's actual maturity and where to contribute |
| `mori-calculator` | #1 | 2026-12-26 07:54:04 | `mori/ci-owns-build` -> `main` | ci: build through Morii-OS/.github against Mori sources |
| `mori-calculator` | #4 | 2026-12-26 08:06:18 | `mori/public-identity` -> `main` | Present mori-calculator as a Mori OS project |
| `mori-calendar` | #1 | 2026-12-26 07:54:00 | `mori/ci-owns-build` -> `main` | ci(build): build mori-calendar with Mori's recipe, not cutefishos/.github's |
| `mori-calendar` | #4 | 2026-12-26 08:06:14 | `mori/public-identity` -> `main` | Present mori-calendar as a Mori OS project |
| `mori-clock` | #1 | 2026-12-26 07:54:08 | `mori/ci-owns-build` -> `main` | ci(build): build mori-clock with Mori's recipe, not cutefishos/.github's |
| `mori-clock` | #4 | 2026-12-26 08:17:38 | `mori/public-identity` -> `main` | Present mori-clock as a Mori OS project |
| `mori-compositor` | #2 | 2026-12-26 07:47:48 | `mori/ci-owns-build` -> `main` | ci(build): build mori-compositor with Mori's recipe, not cutefishos/.github's |
| `mori-compositor` | #5 | 2026-12-26 08:10:12 | `mori/public-identity` -> `main` | Present the repository as Mori Compositor |
| `mori-compositor` | #6 | 2026-12-26 08:48:27 | `mori/identity-status` -> `main` | State the development status where the identity check reads it |
| `mori-compositor` | #7 | 2026-12-26 12:50:43 | `mori/phase4-session-identity` -> `main` | Preselect Mori's session in the greeter |
| `mori-compositor` | #8 | 2026-12-26 12:50:49 | `mori/phase4-runtime-identity` -> `main` | Say Mori where the running system introduces itself |
| `mori-computer-use` | #1 | 2026-12-26 07:53:00 | `mori/readme-identity` -> `main` | docs(readme): Mori first, and what this repository's CI and licence really say |
| `mori-computer-use` | #3 | 2026-12-26 08:48:31 | `mori/identity-status` -> `main` | State the development status where the identity check reads it |
| `mori-core` | #2 | 2026-12-26 07:53:28 | `mori/ci-owns-build` -> `main` | ci(build): build mori-core with Mori's recipe, not cutefishos/.github's |
| `mori-core` | #5 | 2026-12-26 08:22:23 | `mori/public-identity` -> `main` | Present mori-core as a Mori OS project |
| `mori-core` | #6 | 2026-12-26 12:51:19 | `mori/phase4-session-identity` -> `main` | Session: Mori OS is what the greeter lists |
| `mori-core` | #7 | 2026-12-26 12:51:18 | `mori/phase4-runtime-identity` -> `main` | Say Mori in the lid inhibitor, which is where a person would read it |
| `mori-disk-utility` | #1 | 2026-12-26 07:54:11 | `mori/ci-owns-build` -> `main` | ci(build): build mori-disk-utility with Mori's recipe, not cutefishos/.github's |
| `mori-disk-utility` | #4 | 2026-12-26 08:06:25 | `mori/public-identity` -> `main` | Present mori-disk-utility as a Mori OS project |
| `mori-display-manager` | #1 | 2026-12-26 07:53:32 | `mori/ci-owns-build` -> `main` | ci(build): build mori-display-manager with Mori's recipe, not cutefishos/.github's |
| `mori-display-manager` | #4 | 2026-12-26 08:08:11 | `mori/public-identity` -> `main` | Present mori-display-manager as a Mori OS project |
| `mori-display-manager` | #5 | 2026-12-26 12:50:55 | `mori/phase4-session-identity` -> `main` | Start Mori's session by default, and only one that is installed |
| `mori-documentation` | #1 | 2026-12-26 07:53:03 | `mori/readme-identity` -> `main` | readme: the options became a direction, and the plan is linked |
| `mori-documentation` | #2 | 2026-12-26 07:59:16 | `mori/public-identity` -> `main` | docs: name mori-documentation as a Mori OS component |
| `mori-files` | #2 | 2026-12-26 07:53:36 | `mori/ci-owns-build` -> `main` | ci(build): build mori-files with Mori's recipe, not cutefishos/.github's |
| `mori-files` | #5 | 2026-12-26 08:10:24 | `mori/public-identity` -> `main` | Present mori-files as a Mori OS project |
| `mori-framework` | #1 | 2026-12-26 07:53:25 | `mori/ci-owns-build` -> `main` | ci(build): build mori-framework with Mori's recipe, not cutefishos/.github's |
| `mori-framework` | #3 | 2026-12-26 11:49:29 | `mori/fetch-hardening` -> `mori/ci-owns-build` | fetch(pdfium): a second host, pinned trees, and no partial download |
| `mori-framework` | #5 | 2026-12-26 08:17:24 | `mori/public-identity` -> `main` | Present mori-framework as a Mori OS project |
| `mori-icon-theme` | #1 | 2026-12-26 07:54:31 | `mori/ci-owns-build` -> `main` | ci(build): build mori-icon-theme with Mori's recipe, not cutefishos/.github's |
| `mori-icon-theme` | #4 | 2026-12-26 08:08:48 | `mori/public-identity` -> `main` | Present mori-icon-theme as a Mori OS project |
| `mori-installer` | #2 | 2026-12-26 07:54:20 | `mori/ci-owns-build` -> `main` | ci(build): build mori-installer with Mori's recipe, not cutefishos/.github's |
| `mori-installer` | #5 | 2026-12-26 08:08:40 | `mori/public-identity` -> `main` | Present mori-installer as a Mori OS project |
| `mori-installer` | #7 | 2026-12-26 08:21:21 | `mori/attribution-links` -> `main` | docs: correct the upstream attribution link |
| `mori-installer` | #8 | 2026-12-26 13:30:46 | `mori/phase4-runtime-identity` -> `main` | Say Mori where the installer speaks to the person installing |
| `mori-os` | #1 | 2026-12-26 07:56:33 | `mori/foundation` -> `main` | Establish the Mori OS foundation documentation |
| `mori-os` | #2 | 2026-12-26 07:56:38 | `mori/dev-environment` -> `mori/foundation` | Document how Mori is actually developed here, and keep the action logs |
| `mori-os` | #3 | 2026-12-26 07:56:49 | `mori/action-log` -> `mori/dev-environment` | log: keep the Phase 3.5 record as the work happened |
| `mori-os` | #4 | 2026-12-26 07:56:44 | `mori/docs-identity` -> `mori/dev-environment` | Documentation: check it here, and stop pointing a deploy at upstream's site |
| `mori-os` | #5 | 2026-12-26 07:56:54 | `mori/phase4-blueprint` -> `mori/docs-identity` | docs: the licence inventory, the website plan, and the Phase 4 blueprint |
| `mori-os` | #6 | 2026-12-26 07:57:00 | `mori/docs-prose` -> `mori/phase4-blueprint` | docs: name the product in architecture.md, and say what Mori has not published |
| `mori-os` | #7 | 2026-12-26 07:57:05 | `mori/blueprint-evidence` -> `mori/docs-prose` | Bring the Phase 4 blueprint back in line with what has since been measured |
| `mori-os` | #8 | 2026-12-26 07:57:10 | `mori/phase3log-webkit-claim` -> `mori/blueprint-evidence` | Correct the Phase 3 log: WebKit arm64 skipped on a cache hit, not by architecture |
| `mori-os` | #9 | 2026-12-26 07:57:16 | `mori/identity-independence` -> `mori/phase3log-webkit-claim` | Record the organisation-wide identity pass and the package rename plan |
| `mori-os` | #10 | 2026-12-26 07:57:32 | `mori/identity-independence` -> `main` | Integrate the Phase 3.5 documentation and identity tooling |
| `mori-os` | #11 | 2026-12-26 08:50:13 | `mori/identity-markdown-report` -> `main` | Let the identity checker write per-repository Markdown, and stop it inventing errors |
| `mori-os` | #12 | 2026-12-26 09:10:57 | `mori/phase35-final-report` -> `main` | Phase 3.5 final execution report |
| `mori-os` | #13 | 2026-12-26 09:22:27 | `mori/phase35-report-evidence` -> `main` | Phase 3.5 report: full-tree identity evidence and the note class |
| `mori-os` | #14 | 2026-12-26 09:26:42 | `mori/phase35-report-tally` -> `main` | Phase 3.5 report: final tally and third live pass |
| `mori-os` | #15 | 2026-12-26 09:29:25 | `mori/phase35-report-pin` -> `main` | Phase 3.5 report: pin the tally to its measurement |
| `mori-os` | #16 | 2026-12-26 09:43:05 | `mori/phase35-publish-evidence` -> `main` | Phase 3.5 report: the publish guard, read from the job log |
| `mori-os` | #17 | 2026-12-26 10:02:05 | `mori/phase35-acceptance-evidence` -> `main` | Phase 3.5 report: acceptance verdict and final tally |
| `mori-os` | #18 | 2026-12-26 10:36:46 | `mori/phase35-packaging-ci` -> `main` | Phase 3.5 report: packaging CI finished, publish skipped again |
| `mori-packaging` | #9 | 2026-12-26 07:59:29 | `mori/public-identity` -> `main` | Present mori-packaging as a Mori OS project |
| `mori-packaging` | #10 | 2026-12-26 08:50:09 | `mori/readme-accuracy` -> `main` | Say what main does, not what the open branches will do |
| `mori-preview` | #1 | 2026-12-26 07:53:52 | `mori/ci-owns-build` -> `main` | ci(build): build mori-preview with Mori's recipe, not cutefishos/.github's |
| `mori-preview` | #4 | 2026-12-26 08:08:25 | `mori/public-identity` -> `main` | Present mori-preview as a Mori OS project |
| `mori-qt-plugins` | #1 | 2026-12-26 07:54:27 | `mori/ci-owns-build` -> `main` | ci(build): build mori-qt-plugins with Mori's recipe, not cutefishos/.github's |
| `mori-qt-plugins` | #3 | 2026-12-26 08:10:44 | `mori/public-identity` -> `main` | Present mori-qt-plugins as a Mori OS project |
| `mori-screenshot` | #1 | 2026-12-26 07:52:57 | `mori/readme-status` -> `main` | docs: state the repository's actual maturity and where to contribute |
| `mori-screenshot` | #2 | 2026-12-26 07:59:10 | `mori/public-identity` -> `main` | docs: name mori-screenshot as a Mori OS component |
| `mori-settings` | #2 | 2026-12-26 07:53:40 | `mori/ci-owns-build` -> `main` | ci(build): build mori-settings with Mori's recipe, not cutefishos/.github's |
| `mori-settings` | #5 | 2026-12-26 08:25:11 | `mori/public-identity` -> `main` | Present mori-settings as a Mori OS project |
| `mori-settings` | #6 | 2026-12-26 08:48:42 | `mori/markdown-lint` -> `main` | Fix the structural markdownlint findings in the README |
| `mori-settings` | #7 | 2026-12-26 12:51:12 | `mori/phase4-runtime-identity` -> `main` | Name the product correctly on the two pages that name it |
| `mori-system-monitor` | #1 | 2026-12-26 07:54:15 | `mori/ci-owns-build` -> `main` | ci(build): build mori-system-monitor with Mori's recipe, not cutefishos/.github's |
| `mori-system-monitor` | #4 | 2026-12-26 08:08:35 | `mori/public-identity` -> `main` | Present mori-system-monitor as a Mori OS project |
| `mori-terminal` | #1 | 2026-12-26 07:53:44 | `mori/ci-owns-build` -> `main` | ci(build): build mori-terminal with Mori's recipe, not cutefishos/.github's |
| `mori-terminal` | #4 | 2026-12-26 08:15:48 | `mori/public-identity` -> `main` | Present mori-terminal as a Mori OS project |
| `mori-terminal` | #5 | 2026-12-26 08:50:05 | `mori/markdown-lint` -> `main` | Fix the structural markdownlint findings in the README |
| `mori-text-editor` | #1 | 2026-12-26 07:53:48 | `mori/ci-owns-build` -> `main` | ci(build): build mori-text-editor with Mori's recipe, not cutefishos/.github's |
| `mori-text-editor` | #4 | 2026-12-26 08:08:21 | `mori/public-identity` -> `main` | Present mori-text-editor as a Mori OS project |
| `mori-toolkit` | #1 | 2026-12-26 07:53:21 | `mori/ci-owns-build` -> `main` | ci(build): build mori-toolkit with Mori's recipe, not cutefishos/.github's |
| `mori-toolkit` | #3 | 2026-12-26 11:49:22 | `mori/fetch-hardening` -> `mori/ci-owns-build` | fetch(skia): a second host, a pinned tree, and a check that the tree is there |
| `mori-toolkit` | #5 | 2026-12-26 08:12:13 | `mori/public-identity` -> `main` | Present mori-toolkit as a Mori OS project |
| `mori-toolkit` | #7 | 2026-12-26 12:37:33 | `mori/phase4-design-tokens` -> `main` | Design system: Mori OS tokens, measured for accessibility |
| `mori-video-player` | #1 | 2026-12-26 07:53:56 | `mori/ci-owns-build` -> `main` | ci(build): build mori-video-player with Mori's recipe, not cutefishos/.github's |
| `mori-video-player` | #4 | 2026-12-26 08:10:33 | `mori/public-identity` -> `main` | Present mori-video-player as a Mori OS project |
| `mori-wallpapers` | #1 | 2026-12-26 07:54:35 | `mori/ci-owns-build` -> `main` | ci(build): build mori-wallpapers with Mori's recipe, not cutefishos/.github's |
| `mori-wallpapers` | #3 | 2026-12-26 08:10:51 | `mori/public-identity` -> `main` | Present mori-wallpapers as a Mori OS project |
| `mori-webkit` | #1 | 2026-12-26 07:54:46 | `mori/readme-identity` -> `main` | docs(readme): Mori first, and what this repository's CI and licence really say |
| `mori-webkit` | #3 | 2026-12-26 08:48:34 | `mori/identity-status` -> `main` | State the development status where the identity check reads it |
| `mori-xdg-desktop-portal` | #1 | 2026-12-26 07:54:24 | `mori/ci-owns-build` -> `main` | ci(build): build mori-xdg-desktop-portal with Mori's recipe, not cutefishos/.github's |
| `mori-xdg-desktop-portal` | #4 | 2026-12-26 08:04:24 | `mori/public-identity` -> `main` | Present mori-xdg-desktop-portal as a Mori OS project |
| `mori-xdg-desktop-portal` | #6 | 2026-12-26 08:21:29 | `mori/attribution-links` -> `main` | docs: correct the upstream attribution link |


## 10. Appendix B - the 24 closed-without-merge pull requests

| Repository | PR | Closed (UTC) | Source -> target | Title | Reason |
|---|---|---|---|---|---|
| `mori-core` | #1 | 2026-12-26 23:03:04 | `mori/session-branding` -> `main` | Name the session Mori OS in the display manager | content-superseded: both added lines are on `main` verbatim and ship in image 20261226180943; landed through merged mori-core#6 / #7 (measured by scripts/gh/pr-content-overlap.py, 2/2 lines, verdict `landed`) |
| `mori-calculator` | #2 | 2026-12-26 22:02:28 | `mori/readme-identity` -> `mori/ci-owns-build` | docs(readme): Mori first, and the provenance written down | content-superseded: the README rewrite is on `main` verbatim (see the measured comment on each pull request); base branch `mori/ci-owns-build` also carries only the CI change, which belongs to the CI pull request |
| `mori-calendar` | #2 | 2026-12-26 22:02:26 | `mori/readme-identity` -> `mori/ci-owns-build` | docs(readme): Mori first, and the provenance written down | content-superseded: the README rewrite is on `main` verbatim (see the measured comment on each pull request); base branch `mori/ci-owns-build` also carries only the CI change, which belongs to the CI pull request |
| `mori-clock` | #2 | 2026-12-26 22:02:30 | `mori/readme-identity` -> `mori/ci-owns-build` | docs(readme): Mori first, and the provenance written down | content-superseded: the README rewrite is on `main` verbatim (see the measured comment on each pull request); base branch `mori/ci-owns-build` also carries only the CI change, which belongs to the CI pull request |
| `mori-compositor` | #3 | 2026-12-26 22:02:06 | `mori/readme-identity` -> `mori/ci-owns-build` | docs(readme): Mori first, and the provenance written down | content-superseded: the README rewrite is on `main` verbatim (see the measured comment on each pull request); base branch `mori/ci-owns-build` also carries only the CI change, which belongs to the CI pull request |
| `mori-core` | #3 | 2026-12-26 22:02:11 | `mori/readme-identity` -> `mori/ci-owns-build` | docs(readme): Mori first, and the provenance written down | content-superseded: the README rewrite is on `main` verbatim (see the measured comment on each pull request); base branch `mori/ci-owns-build` also carries only the CI change, which belongs to the CI pull request |
| `mori-disk-utility` | #2 | 2026-12-26 22:02:32 | `mori/readme-identity` -> `mori/ci-owns-build` | docs(readme): Mori first, and the provenance written down | content-superseded: the README rewrite is on `main` verbatim (see the measured comment on each pull request); base branch `mori/ci-owns-build` also carries only the CI change, which belongs to the CI pull request |
| `mori-display-manager` | #2 | 2026-12-26 22:02:13 | `mori/readme-identity` -> `mori/ci-owns-build` | docs(readme): Mori first, and the provenance written down | content-superseded: the README rewrite is on `main` verbatim (see the measured comment on each pull request); base branch `mori/ci-owns-build` also carries only the CI change, which belongs to the CI pull request |
| `mori-files` | #3 | 2026-12-26 22:02:15 | `mori/readme-identity` -> `mori/ci-owns-build` | docs(readme): Mori first, and the provenance written down | content-superseded: the README rewrite is on `main` verbatim (see the measured comment on each pull request); base branch `mori/ci-owns-build` also carries only the CI change, which belongs to the CI pull request |
| `mori-framework` | #2 | 2026-12-26 22:02:10 | `mori/readme-identity` -> `mori/ci-owns-build` | docs(readme): Mori first, and the provenance written down | content-superseded: the README rewrite is on `main` verbatim (see the measured comment on each pull request); base branch `mori/ci-owns-build` also carries only the CI change, which belongs to the CI pull request |
| `mori-icon-theme` | #2 | 2026-12-26 22:02:41 | `mori/readme-identity` -> `mori/ci-owns-build` | docs(readme): Mori first, and the provenance written down | content-superseded: the README rewrite is on `main` verbatim (see the measured comment on each pull request); base branch `mori/ci-owns-build` also carries only the CI change, which belongs to the CI pull request |
| `mori-installer` | #3 | 2026-12-26 22:02:35 | `mori/readme-identity` -> `mori/ci-owns-build` | docs(readme): Mori first, and the provenance written down | content-superseded: the README rewrite is on `main` verbatim (see the measured comment on each pull request); base branch `mori/ci-owns-build` also carries only the CI change, which belongs to the CI pull request |
| `mori-installer` | #6 | 2026-12-26 21:45:57 | `mori/public-identity` -> `main` | docs: present mori-installer as a Mori OS project | duplicate: the same public-identity rewrite landed through a later merged pull request; 100% of its added lines are on `main` |
| `mori-preview` | #2 | 2026-12-26 22:02:23 | `mori/readme-identity` -> `mori/ci-owns-build` | docs(readme): Mori first, and the provenance written down | content-superseded: the README rewrite is on `main` verbatim (see the measured comment on each pull request); base branch `mori/ci-owns-build` also carries only the CI change, which belongs to the CI pull request |
| `mori-qt-plugins` | #2 | 2026-12-26 22:02:39 | `mori/readme-identity` -> `mori/ci-owns-build` | docs(readme): Mori first, and the provenance written down | content-superseded: the README rewrite is on `main` verbatim (see the measured comment on each pull request); base branch `mori/ci-owns-build` also carries only the CI change, which belongs to the CI pull request |
| `mori-settings` | #3 | 2026-12-26 22:02:17 | `mori/readme-identity` -> `mori/ci-owns-build` | docs(readme): Mori first, and the provenance written down | content-superseded: the README rewrite is on `main` verbatim (see the measured comment on each pull request); base branch `mori/ci-owns-build` also carries only the CI change, which belongs to the CI pull request |
| `mori-system-monitor` | #2 | 2026-12-26 22:02:34 | `mori/readme-identity` -> `mori/ci-owns-build` | docs(readme): Mori first, and the provenance written down | content-superseded: the README rewrite is on `main` verbatim (see the measured comment on each pull request); base branch `mori/ci-owns-build` also carries only the CI change, which belongs to the CI pull request |
| `mori-terminal` | #2 | 2026-12-26 22:02:19 | `mori/readme-identity` -> `mori/ci-owns-build` | docs(readme): Mori first, and the provenance written down | content-superseded: the README rewrite is on `main` verbatim (see the measured comment on each pull request); base branch `mori/ci-owns-build` also carries only the CI change, which belongs to the CI pull request |
| `mori-text-editor` | #2 | 2026-12-26 22:02:21 | `mori/readme-identity` -> `mori/ci-owns-build` | docs(readme): Mori first, and the provenance written down | content-superseded: the README rewrite is on `main` verbatim (see the measured comment on each pull request); base branch `mori/ci-owns-build` also carries only the CI change, which belongs to the CI pull request |
| `mori-toolkit` | #2 | 2026-12-26 22:02:07 | `mori/readme-identity` -> `mori/ci-owns-build` | docs(readme): Mori first, and the provenance written down | content-superseded: the README rewrite is on `main` verbatim (see the measured comment on each pull request); base branch `mori/ci-owns-build` also carries only the CI change, which belongs to the CI pull request |
| `mori-video-player` | #2 | 2026-12-26 22:02:24 | `mori/readme-identity` -> `mori/ci-owns-build` | docs(readme): Mori first, and the provenance written down | content-superseded: the README rewrite is on `main` verbatim (see the measured comment on each pull request); base branch `mori/ci-owns-build` also carries only the CI change, which belongs to the CI pull request |
| `mori-wallpapers` | #2 | 2026-12-26 22:02:43 | `mori/readme-identity` -> `mori/ci-owns-build` | docs(readme): Mori first, and the provenance written down | content-superseded: the README rewrite is on `main` verbatim (see the measured comment on each pull request); base branch `mori/ci-owns-build` also carries only the CI change, which belongs to the CI pull request |
| `mori-xdg-desktop-portal` | #2 | 2026-12-26 22:02:38 | `mori/readme-identity` -> `mori/ci-owns-build` | docs(readme): Mori first, and the provenance written down | content-superseded: the README rewrite is on `main` verbatim (see the measured comment on each pull request); base branch `mori/ci-owns-build` also carries only the CI change, which belongs to the CI pull request |
| `mori-xdg-desktop-portal` | #5 | 2026-12-26 21:46:00 | `mori/public-identity` -> `main` | docs: present mori-xdg-desktop-portal as a Mori OS project | duplicate: the same public-identity rewrite landed through a later merged pull request; 100% of its added lines are on `main` |


