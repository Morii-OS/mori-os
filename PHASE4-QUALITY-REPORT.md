# Phase 4 — Quality report

Every number in this file came from a command that is named next to it. Where a gate cannot be declared
passed, it is declared not passed, with the finding that stops it. Where something was not measured, it is
listed as not measured rather than counted as passing — a blocked test is never written as a pass, and a
check that has never been run is not evidence.

Two conventions used throughout, because "99% pass" is meaningless without them:

- **passed / failed / blocked / not-tested** are four different states and are always reported separately.
  `blocked` means the journey could not be evaluated on this image (the interface does not exist), not that
  it was skipped to make a number look better.
- **baseline vs new.** A failure that already existed on `main` before Phase 4 is separated from one Phase 4
  introduced. Both are counted; only the second is a regression.

## 1. Gate A — the build

| item | result | evidence |
| --- | --- | --- |
| delivered image built | **pass** — `build.sh exited 0` at 18:26:16, then `ISO OK` | `/data/mori-p4/logs/iso-staged-20261226T181209Z.log` (558,454 B), shipped as `artifacts/mori-os-validation-build.log` |
| image | `mori-os-validation.iso`, **1,667,891,200 bytes**, SHA-256 `95b7d091c1bfc3bb56c393c302ccdaf6eafafe65b00636e72b65470c50320d8c` | `/root/p4/archives/iso-20261226180943/` |
| archive staged | `staged 25 source packages, 51 .deb files, from two builds` (base `20261226140957` + overlay `20261226180943`), and the duplicate-version guard held | same log, 18:12:10 |
| image validation | `scripts/vm/check-iso.sh` on the delivered image → **40 passed, 0 failed**, exit 0 (re-run at 00:08Z, `iso-check-image2-artifact.log`; the 39-check run made while assembling the image was **39 passed, 0 failed** and is preserved as `mori-os-validation-iso-validation-build.txt` — see §2.5 for the assertion the 39 did not include) | artifact `mori-os-validation-iso-validation.txt` (refreshed), `mori-os-validation-iso-validation-build.txt` (original) |
| per-repository CI, as collected | **24 recorded runs across 29 repositories: 23 success, 1 failure** (`mori-clock`); 5 repositories had no run in that window | `/data/mori-p4/test-counts.tsv`, per-run logs in `/data/mori-p4/logs/ci/` (26 files) |
| `mori-website`, measured separately | **success** — run `52003388056`, job *"build, then check what was built"*; the *publish to GitHub Pages* job was **skipped**, so nothing was published | `gh run view 52003388056 --repo Morii-OS/mori-website --log` |

**Gate A is not declared passed for the organisation.** The nightly scheduled build of `mori-packaging`
`main` is red as of this cycle, and that is newer than the table above:

```
run 12  52009694475  event=schedule  2026-12-26T21:15:07Z  main @ 16ea4895
   Debian 13 amd64   cancelled
   Debian 13 arm64   failure  step "Build"
   error: could not find `Cargo.toml` in
     /work/packaging/out/debian/cutefish-computer-use-1.0~git20261226175508.e6b7586
   make[1]: *** [debian/rules:11: override_dh_auto_build] Error 101
```

The same SHA built green end-to-end — including `Install amd64` and `Install arm64` — on the unmerged
branch `mori/phase4-package-identity` in run 11 (`51955752850`, `workflow_dispatch`, 13:40:13Z, `5c70f754`).
So the failure is not a mystery about arm64: it is `mori-packaging#11`, which is still open. That PR is part
of the six-PR chain documented in `PR-TRIAGE.md` §3, and the chain is an owner decision, not something to
merge silently at 23:00 on the last day of the phase. Recorded as owner item **O-1**.

Nothing in this phase published a package, a release, or an image. There is no download URL for anything
built here, and `Publish` was `skipped` in every run that was inspected.

## 2. Gate B — automated tests

### 2.1 The totals

```
$ awk -F'\t' 'NR>1 && $7!="-"{t+=$7; p+=$8; f+=$9} END{printf "%d/%d = %.4f%%\n", p, t, p/t*100}' /data/mori-p4/test-counts.tsv
2451/2452 = 99.9592%
```

- **2,452** tests collected across **19 repositories** that run tests in CI.
- **2,451 passed, 1 failed → 99.9592%**, against the ≥99% target.
- Repositories contributing **zero** tests: **10** — `.github`, `mori-boot-theme`, `mori-computer-use`,
  `mori-documentation`, `mori-icon-theme`, `mori-os`, `mori-packaging`, `mori-screenshot`,
  `mori-wallpapers`, `mori-webkit` (`mori-website` also runs no test runner; it builds and checks the
  artifact). 11 of 30 organisation repositories therefore have no automated test result at all, which the
  percentage cannot show on its own.

### 2.2 The one failure, and which side of the baseline it is on

`mori-clock`, test `Languages/FitTest.EveryPageWithContent/pl`, run `51920705056` on `b158f8b`
(`main`): `99% tests passed, 1 tests failed out of 218`.

- **Classification: baseline.** It fails on `main`, from a CI run of `main`, and no Phase 4 commit touched
  `mori-clock`. Phase 4 introduced **0 new test failures**.
- It is a layout-fit assertion for the Polish translation — a real product defect, and the reason the pass
  rate is 99.9592% rather than 100%.
- A candidate fix was written and **deliberately not pushed**: this host has no Qt 6.8 development packages,
  so the patch could not be built or run. Shipping an unverified patch to a red test would replace a known
  failure with an unknown one. Owner item **O-2**.

### 2.3 Nothing was switched off

A 99% figure is trivially achievable by disabling the failures, so the claim was measured on its own with a
new scanner, `scripts/check-no-disabled-tests.sh` — 12 patterns across CTest (`PROPERTIES DISABLED`,
`SKIP_REGULAR_EXPRESSION`, `add_test … COMMAND /dev/null`), Qt Test (`QSKIP`, `QEXPECT_FAIL`), pytest
(`skip`, `xfail`), unittest, qmake (`EXCLUDE_TESTS`), gtest (`--run-filter=`) and the CI step that runs
`ctest -E` / `ctest -R`.

Writing the scanner produced a finding of its own: the first version matched **nothing** it was supposed to
match, because the patterns used ERE metacharacters (`+ ( ) | ?`) against plain BRE `grep`. The self-test
reported `3 detected, 9 missed` — a scanner that cannot see a disabled test is worse than no scanner, because
it reports confidence. Fixed with `grep -rInE`, and `grep -qxF -e "$pat"` in the control loop (several
patterns begin with `--` and were being parsed as command options).

| control | command | result | log |
| --- | --- | --- | --- |
| the scanner can see every marker | `check-no-disabled-tests.sh --self-test` | **12 detected, 0 missed**, exit 0 | `disabled-tests-selftest.log`, `disabled-tests-controls.log` |
| a clean tree reads clean (negative control) | `check-no-disabled-tests.sh /tmp/cleantree` — real `set_tests_properties(TIMEOUT / ENVIRONMENT / FIXTURES_SETUP / FIXTURES_CLEANUP / RUN_SERIAL)`, bare `ctest --output-on-failure`, bare `pytest -q` | **0 markers, exit 0** | `disabled-tests-controls.log` |
| it finds a marker in a real repository layout (positive control) | copy of `mori-clock/tests` (44 files) with one `QSKIP` appended to `tests/layout/timers/capture.cpp` | **1 marker, exit 1**, naming `capture.cpp:166` | `disabled-tests-positive-control.log` |
| the audit | `check-no-disabled-tests.sh` over **41 trees** (`/root/p4/edit/*`, `/root/p4/ws2/*`), **37,223** candidate source files | **0 markers, exit 0** | `disabled-tests-scan.log` |

The audit printed one note, not a silent exclusion: `excluded 13 line(s) from this script's own fixture
heredocs`. Those lines are the planted markers in `check-no-disabled-tests.sh` itself. They are reported
rather than filtered quietly, because a scan whose own source is invisible is indistinguishable from a clean
tree.

That exclusion had a bug, found by running the finished scanner on the tree it lives in:

```
$ bash scripts/check-no-disabled-tests.sh .
FOUND  QSKIP[[:space:]]*\(              ./scripts/check-no-disabled-tests.sh:64:void Case::skipMe() { …
… 13 markers, exit 1        # every one of them this script's own fixture heredoc
```

The filter dropped hits whose path *began with* the script's absolute path, which works when the audit is
started with absolute roots (`/root/p4/edit/mori-os/`, as `disabled-tests-scan.log` was) and does nothing at
all when the root is relative, because `grep` then reports `./scripts/check-no-disabled-tests.sh:64`. A
repository adopting this script would have been told it contained 13 switched-off tests. It now matches the
filename rather than the invocation-time path — and that is the right generality anyway: a second copy of the
scanner elsewhere is the same case, its fixtures being pattern definitions too. Re-run after the change:

| control | result |
| --- | --- |
| `--self-test` | **12 detected, 0 missed**, exit 0 |
| `.` (this repository, relative root) | **NOTE excluded 13 line(s) … no switched-off test found**, exit 0 |
| a tree with one planted `QSKIP` | **1 marker, exit 1** |
| a clean scratch tree | **0 markers, exit 0** |
| the 41-tree audit, re-run with the fixed script | **0 markers, exit 0** (`disabled-tests-scan-2.log`) |
| `shellcheck scripts/check-no-disabled-tests.sh` | 0 findings |

The lesson is the same one as §2.5 and §3.5, in a third form: **a check that silently stops applying because
of how it was invoked reads exactly like a check that passed.** The absolute-path audit result was never wrong
— 37,223 files, 0 markers — but nothing about its output said whether the exclusion had run at all, which is
why the NOTE line exists and why the relative invocation was added to the control set.

Separately, a manual review of the same trees found only `set_tests_properties` configuring timeouts,
offscreen platforms and fixtures, and one libinput constant named `…_DISABLED_ON_EXTERNAL` — no test that
CI excludes.

### 2.4 The measurement harnesses were themselves tested

| harness | checks | result | log |
| --- | --- | --- | --- |
| `scripts/vm/test-guest-run.sh` | 26 | **26 passed, 0 failed, 0 controls unavailable** | `test-guest-run-rerun3.log`, re-confirmed after the last edit in `test-guest-run-rerun4.log` |
| `scripts/vm/test-install-harness.sh` mode `ok` | 6 | **pass** (reaches `Install`, stops at "no partition labelled Mori") | `install-harness-selftest-ok-2.log` |
| … mode `incomplete` | 3 | **pass** (blames the encoding, never installs) | `install-harness-selftest-incomplete-2.log` |
| … mode `nooffer` | 3 | **pass** (stops before `Install`) | `install-harness-selftest-nooffer-2.log` |
| … mode `oracle` | — | **pass** (records that the stub cannot distinguish the two dictionary spellings) | `install-harness-selftest-oracle-3.log` |
| `scripts/vm/test-power-harness.sh` | 12 | **12 passed, 0 failed** | `power-harness-selftest-2.log` |
| `scripts/vm/test-serial-drive.sh` | 7 | **7 passed, 0 failed** (re-run as `serial-drive-selftest-3.log` after an evidence-string change) | `serial-drive-selftest-2.log`, `serial-drive-selftest-3.log` |
| `scripts/vm/check-iso.sh` | 40 | **40 passed, 0 failed** on the delivered image, plus a negative control that fails on the superseded image (§2.5) | `iso-check-image2-artifact.log`, `iso-check-image1-negative.log` |
| `scripts/check-docs.sh` | **33 documents** | **ok, links, anchors and named-section citations resolve**, 5 structural notes, exit 0 | re-run this cycle over the tracked set (`git ls-files '*.md'`, minus the action logs and handoffs). The gate gained a citation rule this cycle — see below |
| `scripts/iso/read-from-iso.sh` | 2 | exit 0 on two real paths in the squashfs; **exit 1 `NOT IN IMAGE`** on a bogus path | `/data/mori-p4/tmp/iso-read.log`, `ok.exit`, `neg.exit` |

One citation defect was found by reading rather than by running, and then made unrepeatable:
`PHASE4-VM-VALIDATION.md` attributed the shellcheck quoting fixes to `PHASE4-QUALITY-REPORT.md §4`, which is
the journey gate — the static-analysis numbers are in §3.1. `check-docs.sh` now resolves every citation of
the form `SOME-FILE.md §N` against the numbered headings of that file. Three probes were run against the
extended script, and the third is the interesting one:

| probe citation | result |
| --- | --- |
| a citation of a section number that no heading carries (`§`99.9) | **FAIL** — "has no section §99.9" |
| a citation of a file that does not exist (`PHASE4-NOTHERE.\`\`md`, section 1) | **FAIL** — "cites … but no such file is in the tree" |
| `PHASE4-QUALITY-REPORT.md §4` (the original mistake) | **passes** |

The last row is the rule's limit, stated rather than hidden: it checks that a cited section *exists*, not
that it *says what the citing sentence claims*, and it cannot do more: of the 430 `§` references in this
repository's Markdown, **426 of them name no file**. Four name one and are therefore resolved by the rule:
the citation it was written for (§3.1 above), `PACKAGE_IDENTITY_MIGRATION.md §7` in
`MORI-IDENTITY-INDEPENDENCE-REPORT.md`, and the two probe rows of this very table.
Resolving a bare `§9.2` automatically would mean guessing which of nine Phase 4 documents it belongs to, and
a checker that guesses passes for free. The gate caught its own documentation: the first run of the table above came back
**1 problem**, because two of the three probe rows are literal citations and the checker matched them. Both
rows are now written so the pattern does not fire — a file name split across code spans, a section sign
separated from its number — which is the honest cost of a rule like this and is why it belongs in CI rather
than in a convention.

One regression deserves naming, because it is the kind that silently turns a green suite into theatre:
`test-guest-run.sh`'s two negative controls took their "previous revision" from `git show HEAD:…`, which by
then already contained the fix under test. A control comparing a script with itself can never fail, so the
suite first reported 24/1 and then 24/2 — both harness faults, not product faults. It now selects the newest
revision that still *lacks* the marker (`control_revision`), and counts a control whose revision cannot be
found as `controls unavailable` instead of passing it. Full account:
`PHASE4-VM-VALIDATION.md` §5.7.

### 2.5 The bug class that produced false confirmations: reading a symlink from outside its tree

Found while drafting this report, in two places, and it mattered in both.

Debian's `/etc/os-release` is a **symlink to the absolute path** `/usr/lib/os-release`. Any tool that opens
`<mount>/etc/os-release` from the outside therefore reads the *running* system's file, not the mounted one —
and gets whatever answer the running system happens to give.

- `scripts/vm/inspect-installed.sh:56` grepped `/mnt/installed/etc/os-release` while running inside the
  **live** system. Its "installed disk says `ID=mori`" row was therefore an observation about the live
  system — which also says Mori, so it read as confirmation of something it had not measured. The
  installed system's identity is still established, but by two other readings: the boot journey run on the
  disk **booted on its own** (`os-release: id=mori name=Mori OS /usr/lib: id=mori`, and the same journey
  returned `id=debian` on the superseded image, which is the control proving it discriminates), and the
  medium itself. `PHASE4-VM-VALIDATION.md` §9.4 now records the row as withdrawn and re-derived.
- `scripts/iso/read-from-iso.sh` printed `PRETTY_NAME="Ubuntu 22.04.5 LTS"` as a reading of the Mori image,
  with **exit status 0**, because `cat "$root$p"` followed the same absolute link to this build host.

Both readers now resolve links hop by hop inside the tree, refuse a target containing `..`, refuse a chain
longer than six, and refuse a target that is not in the tree. Controls:

| control | expected | result |
| --- | --- | --- |
| absolute link inside the tree | resolved, hop printed, `ID=mori` | pass |
| regular file | printed, no hop line | pass |
| missing path | exit 1 | pass |
| **link to a file outside the tree** | **exit 1, host content never printed** | pass — the log contains 0 occurrences of the planted host marker |
| relative link containing `..` | refused, not guessed | pass |
| plain relative link | resolved | pass |
| two-link cycle | stops after six hops | pass |

`/data/mori-p4/logs/mnt-read-controls.log`. With the fixed reader, the delivered image reports
`/etc/os-release -> /usr/lib/os-release` with `ID=mori`, `NAME="Mori OS"`, `VERSION_ID="1.1"`, and
`/etc/os-release.debian` as `ID=debian`, `BUILD_ID=20261226T181213Z`
(`image2-etc-os-release-fixed.log`); the superseded image reports `/etc/os-release` as a **regular file**
saying `ID=debian`, `BUILD_ID=20261226T155443Z` (`image1-os-release-read.log`). The old-brand reading is the
negative control for `check-iso.sh`'s new assertion, which the 39 checks previously did not have: every one
of them looked at `/usr/lib/os-release`, which was already correct on the bad image.

```
$ bash scripts/vm/check-iso.sh …/iso-20261226140957/mori-os-validation.iso /root/p4/tmp/isocheck-img1
FAIL /etc/os-release is a regular file saying ID='debian' - a Mori system reports as something else
== result: 39 passed, 1 failed ==                      # iso-check-image1-negative.log, exit 1

$ bash scripts/vm/check-iso.sh …/iso-20261226180943/mori-os-validation.iso /root/p4/tmp/isocheck-img2
ok   /etc/os-release -> /usr/lib/os-release, and that file is ID=mori
== result: 40 passed, 0 failed ==                      # iso-check-image2-final.log, exit 0
```


## 3. Gate C — static analysis, dependencies, licences, provenance

### 3.1 Static analysis

`shellcheck 0.8.0` (installed this cycle — `/data/mori-p4/logs/apt-shellcheck.log`) and `pyflakes`. Baseline
measured by exporting `HEAD` (`eecc25c`) to a clean tree and scanning it, so "before" is not an estimate:

```
$ git archive HEAD scripts | tar -x -C /tmp/sc-head          # HEAD = eecc25c
$ (cd /tmp/sc-head && shellcheck -f gcc $(find scripts -name '*.sh'|sort))   # 26 scripts
  HEAD baseline : 65 findings — 0 error, 10 warning, 55 note
$ shellcheck -f gcc $(find scripts -name '*.sh'|sort)                        # 29 scripts
  working tree  : 58 findings — 0 error,  3 warning, 55 note
```

Re-measured after the fixes were committed (`bc12f36`), from the tracked file list rather than a working-tree
guess: **31 scripts, 58 findings — 0 error, 3 warning, 55 note** — the two scripts added later in this cycle
(`vm/no-medium-boot-evidence.sh`, `vm/harness-footprint.sh`, §4.1) contribute no findings at all. The three
warnings are the accepted set
below. The code mix is 21 × SC2015, 15 × SC2016, 9 × SC2012, 4 × SC1091, 2 × SC2034 and one each of SC2086,
SC2035, SC2028, SC2019, SC2018 (/data/mori-p4/logs/static-shellcheck-committed.txt, with 0 pyflakes findings in /data/mori-p4/logs/static-pyflakes-committed.txt).

Seven of the ten baseline warnings were fixed (two of them are the same line in `install-in-guest.sh`), the
one warning the new `gh/pr-base-branch-state.sh` arrived with was fixed too, and the three new scripts added
no notes. Each fix was checked for behaviour change, not just for shellcheck output:

| warning | script | fix | how the fix was shown not to change behaviour |
| --- | --- | --- | --- |
| SC2046 | `vm/check-iso.sh:239` | quoted `$(stat …)` | suite re-run on both images |
| SC1083 ×2 | `vm/install-in-guest.sh:97` | `opts=('a{sv}' 7` | all four `test-install-harness.sh` modes re-run: 21 option values still arrive as strings across three calls |
| SC2125 | `gh/pr-base-branch-state.sh:68` | `lacks='?'` | the whole measurement re-run against the API: output identical to the recorded table |
| SC2054 | `vm/boot-iso.sh:65,72` | quoted `q35,accel=tcg`, `virtio-net-pci,netdev=n0` | the `args=(…)` block dumped element-by-element before and after: **26 elements, identical** (`/data/mori-p4/logs/boot-iso-args-{before,after}.txt`) |
| SC2034 ×3 | `iso/build-staged.sh:182` (`i`), `vm/guest-run.sh:150` (`rc`), `vm/test-serial-drive.sh:142` (`final_driver_rc`) | `for _ in`, dropped a dead `local`, and put the captured exit status into the check's evidence where it had been computed and thrown away | `bash -n` over 29 scripts clean; `test-guest-run.sh` re-run **26 passed, 0 failed**; `test-serial-drive.sh` re-run **7 passed, 0 failed** |


**Three warnings remain, all in `scripts/vm/guest-journeys.sh`, and they are accepted deliberately:**

- `lp_out2` (189) and `nl_restore` (427) — return values of the *second* Launchpad toggle and the NightLight
  restore call. The journeys decide on window counts and property reads, not on those replies.
- SC2010 `ls | grep` (473) — the PackageKit backend probe, whose comment already explains why a plain glob
  was not used.

This script is copied into the guest and its behaviour is recorded in the journey evidence; editing it to
silence a note-level warning would invalidate evidence collected over several hours of TCG boots for no
product gain. Re-do it with the next guest run, not against a deadline.

Python: **8 files, 0 pyflakes findings** (baseline at HEAD: 5 findings over 7 files — an unused local in
`check-identity.py`, three f-strings with no placeholders, and an unused `import sys` in
`fake-installer-service.py`).

### 3.2 Dependencies

From `artifacts/dependency-report.md`, computed from the dpkg database **inside the image**:

- 983 installed packages; **4,094** Depends/Pre-Depends relations checked;
- **0** relations unsatisfied by the shipped system;
- **33** versioned relations satisfied only by a virtual package. `Provides:` in dpkg status carries no
  version, so these cannot be settled from the image; each was resolved by apt during the build, and the
  report lists all 33 rather than summarising them. Version ordering used `dpkg --compare-versions`, i.e.
  Debian's own rules, not a reimplementation.

### 3.3 Provenance

`artifacts/source-provenance.tsv`: **27 rows / 25 distinct source packages**, each with version, source
repository, commit and upstream tarball SHA-256. `cutefish-desktop` appears once per build (`140957`,
`174804`, `180943`) because the delivered image spans two builds — disclosed rather than smoothed over.

- 25 of the 27 rows carry a Mori repository and commit; the exception is `cutefish-ghostty-vt`, which has
  **no Mori commit** — it is an upstream tarball identified by `orig_sha256`
  `333dfce97641ef9b536bb9e08907ad86abaaada50e8f7417b70d9284adef37aa`, building `cutefish-ghostty-vt-dev`.
  A `cutefish-ghostty-vt` fetch reported three `failed command:` lines from zig-test in pass 5 (owner item
  **O-3**).
- The old brand is still visible in package naming by design: **18** installed binary packages begin with
  `cutefish-`, and source names such as `xdg-desktop-portal-cutefish` remain. These are the transitional
  aliases in `PHASE4-PACKAGING-INDEPENDENCE.md`, not missed renames.

### 3.4 Licences

Measured from the GitHub tree API for all 30 repositories (`/data/mori-p4/logs/licence-files.tsv`,
`org-repo-audit.tsv`), not from the README text:

| state | repositories |
| --- | --- |
| root `LICENSE` present | **25** — 20 `BSD-3-Clause`, `mori-terminal` MIT, `mori-icon-theme` GPL-3.0, `mori-boot-theme` GPL-3.0, `.github` GPL-3.0, `mori-wallpapers` `NOASSERTION` (artwork, licensed per file) |
| extra licence files for vendored code | `mori-compositor` ships `LICENSE.apsl`, `LICENSE.chromium`, `LICENSE.sommelier` alongside its own |
| whole-tree licence files, no root statement | `mori-webkit`: **64** in-tree upstream licence files (`Source/WebCore/LICENSE-LGPL-2.1`, `LICENSE-APPLE`, `Source/ThirdParty/{skia,ANGLE,pdfjs}/LICENSE`, …) and a README section stating that port files are BSD-3-Clause — GitHub reports `NONE` because there is no root `LICENSE`, which is correct for a fork |
| licence deliberately declared undecided | `mori-packaging`: its README says the scripts, ISO config and workflows "carry no licence of their own, because no `LICENSE` file exists here. Choosing one is the owner's decision" — and 26 `debian/copyright` files exist in the tree (count verified, matching the README's claim) |
| **no licence file anywhere, and no licence statement in the README** | **`mori-screenshot`, `mori-documentation`, `mori-website`** |

Those three are a real Gate C gap: an original-work repository with no licence at all. They are **not
fixed here**, because choosing a licence for the owner's repositories is a legal decision, not a mechanical
part of a migration, and guessing one would be worse than leaving the gap visible. Owner item **O-4**.

### 3.5 Identity

`scripts/check-identity.py --root /root/p4/ws2 --github`, run at the end of this cycle over the 29 entries in
the checker's own list (`REPOS` — the system components plus `.github`; `mori-website` is not one of them),
against working trees rather than fetched copies:

```
identity validation over 29 repositories in /root/p4/ws2
  not present: .github
classified: note 3, ok 221
0 error(s) across 0 repository(ies)        # exit status 0
```

`/data/mori-p4/logs/identity-final.log`, machine-readable copy `identity-final.json`.

- 28 of the 29 have a checkout under `/root/p4/ws2`. `.github` is **not present** there, so it is reported as
  skipped and contributes no classifications rather than being counted as passing.
- **note 3** are inherited references that must stay (wire identifiers, package names, attribution lines);
  **ok 221** are positive identity confirmations; **0 warn, 0 error**.
- The identity errors this script is designed to catch — an image presented as Mori's with no provenance, a
  badge reporting another organisation's repository, a README that opens by naming the upstream product as
  the product — are **0**.

The first re-run of this cycle produced **`note 31, ok 165`** from the same trees, and the difference was the
measurement, not the product: `--github` reads each repository's About description and topics through the API,
and the shell that ran it had not sourced the credentials, so 28 repositories fell back to the note
*"metadata not readable (no gh or no token)"* — each one losing two `ok` classifications and gaining one note.
The count changed by exactly that arithmetic (ok −56, note +28). A checker whose pass count depends on
whether a token happened to be exported does not say what it looks like it says; the run above is the one with
credentials present, and the token-less output is kept as the demonstration in
`/data/mori-p4/logs/identity-now.json`.

## 4. Gate D — the fourteen journeys

Measured twice on real guests, not simulated, plus a control that moved the number:

| medium | ok | fail | blocked | total | evidence |
| --- | --- | --- | --- | --- | --- |
| **installed** system, first boot from its own disk | **11** | 0 | 1 | 12 in-guest journeys | `vm/mori-inst3-20261226T210228Z-36631.out`, `logs/vm-journeys-installed-2.log` |
| **live** system from the delivered ISO | **11** | 0 | 1 | 12 | `vm/mori-live5-20261226T214423Z-47287.out` |
| live, negative control (`GUEST_ENV=JOURNEY_WM_APP=cutefish-calculator`) | 10 | 0 | **2** | 12 | `vm/mori-live5-20261226T215638Z-57256.out` |
| restart and shutdown, installed system | 2 | 0 | 0 | 2 | `vm/mori-power-20261226T212256Z-40600.out`, `vm/mori-power2-20261226T212559Z-41462.out` |

**Gate D: 13 of 14 journeys measured ok, 1 blocked, 0 failed.** The blocked journey is `workspaces`: the
compositor's own introspection of `org.cutefish.Dock` and `org.cutefish.WindowDebug1` returns
`names mentioning workspace/desktop/virtual: 0` — the interface does not exist on this image, so the journey
is recorded as a known issue, not as a tick.

The control matters more than the pass count: pointing the window journey at a fixed-size dialog moved
`ok=11` to `ok=10` with a `blocked` that names the app, the geometry asked for and kept
(220x443 → 280x503) and the compositor function (`wm::WindowState::canSnap()`). Nothing changed in the guest
between the two runs. A journey runner that cannot fail is not a measurement; `scripts/vm/guest-journeys.sh`
was also run on this host — which is not Mori and has no Mori session — and has never passed there
(`0 ok, 9 fail, 3 blocked`).

### 4.1 The installed disk, booted three more ways

Every boot up to this point attached the ISO with `-cdrom`, because `scripts/vm/boot-iso.sh` did so
unconditionally — so "it boots from its own disk" had never been tested on a machine without a drive.
Three runs were then performed, with `scripts/vm/no-medium-boot-evidence.sh` executed inside each guest
by `scripts/vm/guest-run.sh`; the full matrix, timings and the harness's own footprint on the disk are in
the artifact `mori-os-validation-vm-installation.md` §3 and §5. Only the summary is stated here:

| configuration | optical device seen by the guest | result |
| --- | --- | --- |
| medium dropped (`NO_CDROM=1`) | **still present** — `sr0 rom 2048 QEMU DVD-ROM`, `/proc/sys/dev/cdrom` exists | booted; and the run says in its own VERDICT line that it did **not** test an absent drive |
| medium dropped and `-nodefaults` (`NO_DEFAULTS=1`) | none: 0 rom, 0 sr, `/proc/sys/dev/cdrom` absent, 0 optical lines in dmesg | **booted**, `system state: running`, `failed units: 0`, `cutefish-dm active/enabled`, 978 packages |
| as above with **factory `OVMF_VARS.fd`** — firmware that never saw the installation | none | **booted** via `Boot0001 "UEFI Misc Device"`, same health |

The middle row is the one that changed what this phase knew: removing `-cdrom` removes the *medium*, not
the drive, because QEMU builds an empty IDE CD-ROM into a q35 machine by default. A test written on the
assumption that the flag meant "no drive" would have reported a result it had not measured; the evidence
script's verdict line refused to, and `NO_DEFAULTS` was added and measured against it. Both scripts are
`shellcheck`-clean (0 findings), and the argument list was dumped element-by-element before and after the
change: **35 elements unchanged** for every existing invocation (`boot-iso-args-default.txt` vs
`boot-iso-args-default-file-before.txt`), 33 with `NO_CDROM=1`, 34 with `NO_DEFAULTS=1`.
`test-power-harness.sh` re-run afterwards: **12 passed, 0 failed** (`power-harness-selftest-3.log`).

`scripts/vm/harness-footprint.sh` was written for the same reason, and it is the reason this section can
say what the disk owes to the harness: `/etc/mori-validation-harness.note` (662 B) plus
`console=ttyS0` on 3 lines of `/boot/grub/grub.cfg`, four sleep targets masked, and
`/etc/cutefish-dm.conf` written by the harness — while `/etc/default/grub`, mode 644 and stamped during
the install, carries **no `console=` at all**. So the Mori session behind the 13 ok journeys was reached
under harness-enabled autologin, and the product's own installed system would boot silently on a
serial-only machine (known issue KI-16 in `mori-os-validation-known-issues.md`).

## 5. Gate E — security

**Gate E is NOT passed.** Zero critical and zero high findings in core is the target, and three findings
remain open. None of them was introduced in this phase; all of them are in code that ships.

| id | severity | finding | where | status |
| --- | --- | --- | --- | --- |
| S-1 | **high** | The installer's polkit action allows any **active local session** to install — i.e. to erase disks — with **no authentication**: `<allow_active>yes</allow_active>`. The action id, the vendor string `Cutefish` and `vendor_url` still pointing at `github.com/cutefishos` are separate identity issues in the same file. | `mori-installer/daemon/org.cutefish.installer.policy:9` (action id) and `:15` (`allow_active`) | **not overridden.** The autologin live session is an active session, so the ISO as shipped grants this to anyone who can sit at the console. Changing the default is a product decision about the installer's UX (the live session has no agent to authenticate against), so it is recorded, not silently tightened. |
| S-2 | **high** | The build fetches vendored third-party code (`Skia`, `PDFium`) through scripts whose downloads are not verified. | `mori-toolkit` `debian/…/fetch-skia.sh`, `mori-framework` `…/fetch-pdfium.sh` | fixes exist and are **open PRs**: `mori-toolkit#6` *"Build: make the vendored fetch-skia.sh fetch verifiable"*, `mori-framework#6` *"… fetch-pdfium.sh …"*, both `head=mori/ci-owns-build`, base `main`. Phase 3.5 fetch-hardening stashes are parked (owner item **O-5**). |
| S-3 | medium | A failed D-Bus read is indistinguishable from an incomplete option set: `call.read(map)`'s return value is discarded, and every disagreement then replies `Incomplete options`. | `mori-installer/daemon/installerservice.cpp:137` | recorded, **not patched**. This is the reason the installer's "Incomplete options" error conflated two faults and cost a VM run to diagnose (`PHASE4-VM-VALIDATION.md` §9.2). Fixing the message is easy; the interesting part is that a caller cannot tell whether the encoding or the content was wrong. |

Also disclosed rather than counted:

- The delivered image's grub entry is installed with `--bootloader-id=debian`
  (`mori-installer/daemon/installjob.cpp:499`). It is a **product string**, visible in the firmware boot
  manager, and it was deliberately not patched during validation, because changing the ESP directory name of
  an installer under test would confound the installation result with a boot-path change.
- The installed system ships **no `console=` kernel parameter and no sshd**, so a headless guest can only be
  reached through the physical serial console. That is the safer default; it is stated here because it
  shaped the harness design and the timing of every run.
- **No branch is protected, anywhere in the organisation.** `GET /repos/Morii-OS/<repo>/branches/main/protection`
  was queried for all 30 repositories with both credentials (`/data/mori-p4/logs/org-protection.tsv`): the
  read-only token answers **403 for all 30**, the push token answers **404 "Branch not protected" for all 30**.
  Nothing requires a review, a passing check, or a signed commit before a merge to `main`; 89 merged pull
  requests were recorded on 2026-12-26 alone (`PR-TRIAGE.md` §9). Owner item **O-6** is therefore no longer
  "unreadable" but "unprotected: decide whether to add protection, and to which repositories".
  An earlier draft of this report wrote *not-tested* for this row, on the strength of the 403 alone. That was
  the same measurement error as §3.5: a question asked with a credential that cannot answer it is not a
  measurement of the system, it is a measurement of the credential.

## 6. Gate F — reporting

This file, plus `PHASE4-FINAL-REPORT.md`, and the nine artifacts. Every gate above cites its log path, and
the two artifacts that had to be produced as files — the VM installation report and the known issues report —
are in `/root/p4/archives/iso-20261226180943/artifacts/` with this cycle's timestamp.

## 7. Not measured in Phase 4

Deliberately listed, because an absent row is how a report lies:

- **Performance.** No frame rate, boot time on hardware, memory or power figure. Everything ran under QEMU
  TCG because this host has no `/dev/kvm` (`/dev/kvm` absent, nested virtualisation unavailable), so no wall
  clock number here describes a real machine.
- **A password at the greeter.** The installed system's `cutefish-dm` was configured for autologin by
  `scripts/vm/enable-autologin.sh`, because a validation host with no display cannot type at a greeter.
  The compositor, the display manager and the session file starting and staying up is therefore proven;
  the authentication path is not. §4.1, and `mori-os-validation-vm-installation.md` §5.
- **BIOS boot.** The image is hybrid (`55aa`, El Torito catalogue present) and the BIOS entries were read
  from `live.cfg`, but every boot performed was UEFI/OVMF.
- **arm64.** No arm64 medium was built or booted.
- **Encrypted installation.** LUKS2 is in the installer's option set; it was not exercised.
- **Upgrade path.** `upgrade-check.sh` ran against a real Debian 13 chroot (`PHASE4-PACKAGING-INDEPENDENCE.md`
  §7), but no installed Mori system has been upgraded, because none existed before this cycle.
- **The 33 virtual-package relations**, as explained in §3.2 — verifiable from the archive, not from the image.
- **`.github` identity**, as explained in §3.5 — no clone in the scanned root.
- **Real hardware, real peripherals, non-English installers, and multi-monitor.** None were touched.
