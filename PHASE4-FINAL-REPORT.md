# Phase 4 — final report

Written 2026-12-27 (UTC). Repository state: `mori-os`, branch `mori/phase4-implementation`.
Image state: `mori-os-validation.iso`, build id `20261226T181213Z`, volume `MORI_LIVE_20261226-18:12`.

**Phase 4 is complete and is not accepted.** Complete means: the work in the phase brief was done, an image
was built, that image was installed into a disposable virtual machine, the installed system was booted
without the medium, and the results of all of it are measured rather than asserted. Not accepted means:
Gate E is open with three findings, the organisation's own scheduled build of `main` is red, `mori-os#19`
is not merged, and eleven decisions belong to the owner and cannot be taken from here (§11).

Every number below was produced by a command whose output is on disk. Where a number could not be produced,
the row says so instead of estimating.

---

## 1. What Phase 4 delivered

| milestone | delivered | evidence |
|---|---|---|
| **M1 — baseline build** | a Debian 13 (trixie) chroot on a host with no `/dev/kvm` and no loop devices, and a measured baseline of the system it had to reproduce | `PHASE4-IMPLEMENTATION-LOG.md` §2026-12-26 (4 vCPU, 7 935 MB, `losetup` fails with `failed to set up loop device`, `modprobe loop` → `Module loop not found`) |
| **M2 — packaging independence** | the rename expressed as a Debian migration rather than as a find/replace: binary names move, source names do not; transitional packages, epochs, an upgrade test that runs against a real `trixie` chroot | `PHASE4-PACKAGING-INDEPENDENCE.md`; 171-file archive, 25/25 projects OK; migration test corrected two checks that had never run |
| **M3 — design tokens** | tokens in one place, measured for contrast, plus the **accent drift** defect the tokens exposed: three arrays held the same seven colour names in different orders, so clicking the first swatch applied blue and asked for sage | `PHASE4-DESIGN-SYSTEM.md`; `mori-toolkit` `32649e2`, `mori-settings` `6eb905d`; merged as `mori-toolkit#7` → `a419a30` |
| **M4 — runtime and session identity** | the running system says Mori where a person reads it: session entry, greeter, compositor, settings pages, lid inhibitor — while protocol names stay put | `PHASE4-DESKTOP-INTEGRATION.md`; merged PRs in `mori-compositor` (#7, #8), `mori-core` (#7), `mori-settings` (#7), `mori-display-manager` (#5), `mori-installer` (#8) |
| **M5 — installer** | the installer's D-Bus contract measured **against the daemon that ships**, not against a stub; the `Incomplete options` conflation traced to a discarded `call.read()` return | `PHASE4-INSTALLER.md`, `PHASE4-VM-VALIDATION.md` §9.2 |
| **M6 — ISO build** | two reproducible-enough staged image builds, with a manifest, a provenance table and a validation script that runs without mounting anything | `PHASE4-ISO-BUILD.md`; §2 below |
| **M7 — VM validation** | the image booted, fourteen journeys run, an **actual installation** performed on a disposable disk, and that disk booted four different ways | `PHASE4-VM-VALIDATION.md` §5, §9–§11; `mori-os-validation-vm-installation.md` |
| **M8 — quality and reporting** | six gates measured with their failures kept visible, a nine-artifact evidence set, and the organisation-wide pull-request inventory | `PHASE4-QUALITY-REPORT.md`, `PR-TRIAGE.md`, this file |

**Code and tooling written here, not elsewhere:** 31 shell scripts and 8 Python files under `scripts/`, of
which the image-and-VM harness (`iso/build-staged.sh`, `iso/image-manifest.py`, `iso/read-from-iso.sh`,
`vm/check-iso.sh`, `vm/boot-iso.sh`, `vm/guest-run.sh`, `vm/guest-journeys.sh`, `vm/install-in-guest.sh`,
`vm/inspect-installed.sh`, `vm/power-journeys.sh`, plus four self-testing harnesses) had never been run
against a real image before this cycle — and found bugs in itself, in the installer and in the image.

**Product bugs found by this cycle's engineering, not by reading:**

1. The installer's D-Bus option dictionary arrived as `a{sv}` variants that its own service could not
   distinguish from a bad encoding, and the reply `Incomplete options` conflated *wrong type* with *wrong
   content* — cost a VM run to separate (`PHASE4-VM-VALIDATION.md` §9.2, finding S-3 / KI-3).
2. The accent list existed in three places with different orders (§1, M3).
3. `/usr/share/icons/Cutefish` is still what `Theme::iconTheme` defaults to and still what the image ships.
4. `mori-packaging`'s `pages.yml` cannot publish anything (§12.5).
5. An installed Mori system is **silent on a machine with no screen**: its own GRUB entry carries no
   `console=` parameter and the image ships no sshd (KI-16).
6. The **absolute-symlink class**: `/etc/os-release` → `/usr/lib/os-release` read from outside its tree
   reads the *host*, which had two validators confirming the wrong operating system with exit 0
   (`PHASE4-QUALITY-REPORT.md` §2.5, `PHASE4-VM-VALIDATION.md` §13).

---

## 2. The image

| | |
|---|---|
| path | `/root/p4/archives/iso-20261226180943/mori-os-validation.iso` |
| size | **1,667,891,200 bytes** |
| SHA-256 | `95b7d091c1bfc3bb56c393c302ccdaf6eafafe65b00636e72b65470c50320d8c` |
| checksum file | `…/mori-os-validation.iso.sha256`, and `artifacts/mori-os-validation.sha256` |
| architecture / firmware | amd64, UEFI (OVMF) — hybrid `55aa` + El Torito catalogue present, **BIOS boot never exercised** |
| build id / volume id | `20261226T181213Z` / `MORI_LIVE_20261226-18:12` |
| packages in the live image | **983** (`artifacts/package-manifest.tsv`, 984 lines with header) |
| built by Mori | **25** of 983; 958 from Debian |
| dependencies | **4,094** Depends/Pre-Depends relations checked, **0 unsatisfied**, **33** met only by a virtual package (`artifacts/dependency-report.md`) |
| source provenance | **27 rows, 25 distinct sources**, upstream tarballs pinned by SHA-256 (`artifacts/source-provenance.tsv`) |
| file list | 59,151 paths (`artifacts/mori-os-validation-file-list.txt`) |
| build log | 8,522 lines / 558,454 bytes (`artifacts/mori-os-validation-build.log`) |
| status | **a development and validation image. Not published, not signed, not a release. There is no download URL for it and none is invented here.** |

The superseded first image is kept, not deleted: `iso-20261226140957/mori-os-validation.iso`,
1,667,891,200 bytes, SHA-256 `ef6225890840a8b718f828245a37167b59e98fa7c75973afda8ba3740e0b584b`.

`scripts/vm/check-iso.sh` now runs **40 assertions** against the medium without mounting it. On the
delivered image: **40 passed, 0 failed, exit 0** (`/data/mori-p4/logs/iso-check-image2-artifact.log`).
On the superseded image it reports **39 passed, 1 failed**, and that single failure is the point: the
fortieth assertion was written this cycle after discovering that all thirty-nine existing assertions read
`/usr/lib/os-release` directly, so none of them could see that `/etc/os-release` — the file a booted system
actually opens — resolved out of the tree to the host's. The check was proved to discriminate before it was
trusted (`PHASE4-QUALITY-REPORT.md` §2.5).

---

## 3. VM boot and installation evidence

Nothing in this section is a live-boot claim dressed up as an installation. **The image was installed and
the installed system was then booted as its own system.**

Host: QEMU `1:6.2+dfsg-2ubuntu6.32`, q35, **TCG only** (`/dev/kvm` absent, no `vmx`/`svm` in `/proc/cpuinfo`,
`hypervisor` flag present — this sandbox is itself a guest). Nested virtualisation is unavailable, so no
timing figure here describes real hardware and none is used as a quality signal.

| what | result | transcript |
|---|---|---|
| live boot of the delivered image | reached a login prompt; `system state: running`; `failed units: 0` | `PHASE4-VM-VALIDATION.md` §5 |
| **installation** onto a disposable qcow2 disk, driven from the live system over the serial console | completed; verified from the **target disk**, because the guest was suspended out from under the installer at 19:48 and no completion marker was printed | `vm/mori-live3-20261226T193632Z-17017.out`; §9.3 |
| installed system, booted as its own system | `BdsDxe: starting Boot0008 "debian"` … `root=/dev/vda2 LABEL="Mori" UUID=7d5fc60c-126c-4fe8-9ba0-4374d9a059e9` | §9.5 |
| installed disk, **ISO removed from the drive** (`NO_CDROM=1`) | booted; Boot0008 "debian"; **and `sr0` was still there** — QEMU builds an empty IDE CD-ROM into q35, so dropping `-cdrom` removes the medium, not the device | §9.6, `mori-nocd-20261227T002106Z-104475.out` |
| installed disk, **no optical device at all** (`NO_CDROM=1 NO_DEFAULTS=1`) | booted; no optical device reported by the guest | §9.6, `mori-nodev-20261227T002717Z-104946.out` |
| installed disk on **factory `OVMF_VARS.fd`** — firmware that has never seen this installation | `BdsDxe: starting Boot0001 "UEFI Misc Device" from PciRoot(0x0)/Pci(0x4,0x0)/HBAS1(…)/PRTN(…)/FILE(\EFI\BOOT\BOOTX64.EFI)` — the fallback path works, which is what a real machine bought new needs | §9.6, `mori-freshnv-20261227T003853Z-105620.out` |
| restart and shutdown, on the installed system, through the product's own session interface | `POWER_REQUEST reboot` → same QEMU process back through the firmware: **restart**; `POWER_REQUEST powerOff` → qemu pid gone, recorded exit `0`, zero new firmware banners: **shutdown** | §11 |

The installed system, read back inside the guest (`mori-os-validation-vm-installation.md` §4):

```
packages installed (dpkg "ii"):        978      not-installed entries: 0
system state:                         running   failed units: 0
display manager unit:                 cutefish-dm   active / enabled
greeter unit named "sddm":            inactive / not-found   (correct: Mori does not use sddm)
packages named cutefish-*:            17        packages named mori-*: 6
no cutefish-installer on the disk:    confirmed (the live installer is not installed)
installer log:  /var/log/installer/cutefish-installer.log   385 lines / 12,615 B / mode 0600 / 19:48:04
bootloader id:  debian                ESP:  \EFI\BOOT and \EFI\debian
os-release ID:  mori                  systemd-analyze: 58.821s / 57.498s under TCG (not a hardware figure)
```

32 guest transcripts are retained under `/data/mori-p4/vm/`; every boot in the table above ran against a
**qcow2 overlay**, so the base disk was never mutated and each run was repeatable. No test was run on any
machine but this sandbox.

The harness's own fingerprints on that disk are listed separately from the product's
(`scripts/vm/harness-footprint.sh`, §9.7): `/etc/mori-validation-harness.note` 662 B; three
`console=ttyS0` lines in `/boot/grub/grub.cfg` (5,088 B, mode 600, mtime 20:19:32) against **zero** in
`/etc/default/grub` (1,534 B, mode 644, mtime 19:41:07); four sleep targets masked; `serial-getty@ttyS0`
enabled at runtime. Consequence, stated plainly: **the fourteen journeys ran under harness autologin**, so
the greeter's password path is not proven (KI-16 records the other half — a real headless machine would see
nothing at all).

---

## 4. Gates A–F

| gate | verdict | the actual numbers |
|---|---|---|
| **A — build** | **passed for the image; NOT passed for the organisation** | two amd64 images built; 40/40 image assertions; `mori-packaging` CI run **11** (`51955752850`, head `5c70f75`) completed **success**, 10 jobs (9 success, `Publish` skipped) — both architectures at the fixed head. Run **12** (`52009694475`, `schedule`, `main` @ `16ea4895`) completed **failure**: arm64 `error: could not find Cargo.toml at cutefish-computer-use-1.0~git20261226175508.e6b7586`, amd64 `cancelled`, `Repository`/`Install` skipped. Owner item **O-1** |
| **B — tests** | **passed: 99.9592%, no disabled tests, baseline separated** | **2,452** collected, **2,451** passed, **1** failed across **19** repositories. The one failure — `mori-clock` `Languages/FitTest.EveryPageWithContent/pl`, run `51920705056` @ `b158f8b` — is **on the baseline**, so **0 new failures** were introduced by this phase. Disabled-test scan: **41 trees / 37,223 files → 0 markers**, and the scanner's own self-test detected **12 of 12** planted markers, plus a live positive control (`QSKIP` in `mori-clock/tests/layout/timers/capture.cpp` → 1 marker, exit 1). Eleven repositories contribute **no** test result at all and must be quoted with the percentage (KI-10). The scanner itself was corrected this cycle: running it on its own tree with a relative root reported **13 phantom markers**, all of them its own fixture heredocs, because the self-exclusion matched the script's absolute path (`PHASE4-QUALITY-REPORT.md` §2.3) |
| **C — static, dependencies, licences, provenance** | **passed, with named gaps** | shellcheck 0.8.0: **31 scripts, 58 findings — 0 error / 3 warning / 55 note**, down from a measured baseline of **65 (0/10/55)** at `eecc25c`; the 3 remaining warnings are in `scripts/vm/guest-journeys.sh` and are accepted with reasons because that script is copied into a guest whose evidence is already collected. pyflakes: **8 files, 0 findings** (baseline 5 over 7 files). Dependencies: **4,094 / 0 unsatisfied / 33 virtual-only**. Licences: **30** repositories — **25** carry a root `LICENSE` (20 BSD-3-Clause, 3 GPL-3.0, 1 MIT, 1 NOASSERTION), **5** carry none anywhere; `mori-packaging` has 26 `debian/copyright` files and states its licence is undecided. Provenance: 27 rows / 25 sources, upstream tarballs pinned by SHA-256. Identity scan: **29 repositories → 221 ok, 3 notes, 0 errors** (`/data/mori-p4/logs/identity-final.log`, re-confirmed as `identity-close.log` after the final edits) |
| **D — the fourteen journeys** | **13 measured ok, 1 blocked, 0 failed** | the blocked one is `workspaces`: the compositor's own introspection of `org.cutefish.Dock` and `org.cutefish.WindowDebug1` reports `names mentioning workspace/desktop/virtual: 0`, so the interface does not exist on this image. It is recorded as **blocked, not passed** (KI-9). Window management is measured on bounds, not on a screenshot: `62,34,900,640 → 182,114,900,640 → 82,54,840,580 → snapped to 0,32,512,644, state reported by the compositor: primary-snapped`, and logout is proven by the compositor PID changing (`781 → 3078`) with the greeter bringing a new session up |
| **E — security** | **NOT passed** | zero critical, **two high and one medium still open**: S-1 `allow_active=yes` on the installer's polkit action — anyone who can sit at the console of this live image can erase disks with no authentication (`mori-installer/daemon/org.cutefish.installer.policy:15`); S-2 vendored Skia/PDFium fetched by scripts whose downloads are not verified (fixes are the open PRs `mori-toolkit#6`, `mori-framework#6`); S-3 the discarded `call.read(map)` return at `mori-installer/daemon/installerservice.cpp:137`. None was introduced by Phase 4; all three ship |
| **F — reporting** | **passed** | ten documents in `mori-os` (`PHASE4-ARCHITECTURE`, `-IMPLEMENTATION-LOG`, `-PACKAGING-INDEPENDENCE`, `-DESIGN-SYSTEM`, `-DESKTOP-INTEGRATION`, `-INSTALLER`, `-ISO-BUILD`, `-VM-VALIDATION`, `-QUALITY-REPORT`, this `-FINAL-REPORT`), plus `PR-TRIAGE.md`, plus the nine artifacts (§14). `scripts/check-docs.sh`: **ok, 33 documents, links/anchors/section-citations resolve, 5 structural notes, exit 0** |

No gate was converted from a failure into a pass by relaxing its check. Where a check was changed, the
change made the verdict **more** likely to fail: the fortieth ISO assertion, the `read_from_tree` symlink
rule that invalidated one reported row, the `control_revision` fix that first turned two green controls into
failures, and the boot-window elapsed-time fix that exposed a hand-stopped run as one.

---

## 5. Tests: totals and failures

```
collected 2,452   passed 2,451   failed 1   disabled 0   new failures 0
pass rate 99.9592 %      (target: >= 99 %, with baseline and new failures separated)
```

Per-repository counts are in `/data/mori-p4/test-counts.tsv`: `mori-toolkit` 774, `mori-disk-utility` 301,
`mori-clock` 218 (217 pass / 1 fail), `mori-compositor` 183, `mori-settings` 178, `mori-framework` 198,
`mori-terminal` 108, `mori-calendar` 92, `mori-text-editor` 77, `mori-preview` 66, `mori-video-player` 58,
`mori-system-monitor` 49, `mori-calculator` 43, `mori-installer` 43, `mori-files` 33, `mori-core` 25
(seven suites), `mori-qt-plugins` 3, `mori-display-manager` 2, `mori-xdg-desktop-portal` 1.

**11 repositories contribute no automated test result** — `.github`, `mori-boot-theme`, `mori-computer-use`,
`mori-documentation`, `mori-icon-theme`, `mori-os`, `mori-packaging`, `mori-screenshot`, `mori-wallpapers`,
`mori-webkit`, and `mori-website` (which builds and checks an artifact but runs no test runner). The
percentage and this hole are quoted together, because 99.9592 % of the measurable set says nothing about
the unmeasurable one.

Splitting the single failure: it is a `mori-clock` layout/translation test (`Languages/FitTest.EveryPageWith
Content/pl`) that fails on `main` at `b158f8b` **before** anything in Phase 4 ran, and it is not in code this
phase touched. A candidate patch exists locally, was **not** pushed, and is owner item **O-2** — it cannot be
built or run in this sandbox (no Qt 6.8 development environment), and shipping an untested fix to a red test
would convert a known failure into an unknown one.

The four categories were kept separate rather than folded together: **passed** 2,451, **failed** 1 (the
`mori-clock` row, baseline), **blocked** 1 (the `workspaces` journey), **not tested** everything listed in
`PHASE4-QUALITY-REPORT.md` §7 — performance, BIOS boot, arm64, LUKS2, upgrades, real hardware, non-English
installers, multi-monitor, and the greeter password path. No blocked or not-tested item was counted as passed.

---

## 6. `mori-os#19`

**Status: open. Not merged.** https://github.com/Morii-OS/mori-os/pull/19

| | |
|---|---|
| title | Phase 4: implementation record, written as the work runs |
| branch | `mori/phase4-implementation` → `main` |
| head at the time of writing | `72c0baf1075be6f52c8f98dc99e04202e8c07330` |
| diff | **50 files, +9,509 / −6, 36 commits**, measured from the API at that head |
| mergeability | `mergeable: true`, `mergeable_state: clean` — the state when a head's check has finished; it reads `unstable` while the check runs |
| checks | 1 check run, *"links, anchors, whose document this is"* (`docs-check.yml`) — **success at `72c0baf`** (run `52037782449`, job `160899175445`), and success on every head this branch has carried |
| review | **none** — 0 of 38 open pull requests in the organisation has any review, all three tokens resolve to one account (`mockifylab`), and no branch protection requires a review (§12.4) |
| body | rewritten four times this cycle: **1,766 → 7,229 → 8,758 → 12,579 characters** (12,641 bytes), the last posted `2026-12-27T01:27:47Z`. The earlier `403` on the write endpoint was the read-only token, not a permissions problem with the pull request |

These figures are self-referential by construction: the commit that records them touches only this file and
moves the head by one, so whatever head the pull request ends at, this table is at least one commit stale. It
is therefore stated against a named head with the staleness declared rather than chased — anyone merging this
branch should re-read the head, the `mergeable_state` and the check conclusion from the API rather than from
here, and the figures quoted at the end of this phase were re-read from the API after the push.

The old body was a status note that said "four of the ten" documents existed and that "nothing has booted a
Mori image yet". Both were false by the time it was rewritten. The body now names the commits, the measured
results, the bugs this cycle fixed, the findings it deliberately did **not** fix, and **eight numbered
acceptance items**. With this report landed, items 1–4 are met — the image, the installation, the test and
disabled-test measurements, and this document — and **three remain open: 5 (Gate E: the polkit default and the
vendored-fetch fixes), 6 (`main`'s red scheduled build), and 7 (a second image built from the merged state,
installed once more)**. Item 8 is not a criterion; it is the sentence a reader should see first about what was
never booted.

**It was not merged, deliberately.** The phase rule is: never merge with failing required checks, and never
merge `mori-os#19` before Phase 4 acceptance. Gate E is open, so acceptance has not happened; and because no
branch in the organisation is protected, "merge it" is a decision nobody would be stopped from reversing.
Merging it now would also put Phase 4's record on `main` from a head that has never been built into an image.

---

## 7. Organisation-wide pull-request inventory, and the recommendation

Measured through the API on 2026-12-27, all 30 repositories (`/data/mori-p4/logs/org-pr-states.tsv`,
`org-open-prs.tsv`; the per-PR detail with the content measurements is `PR-TRIAGE.md` §4):

| | count |
|---|---|
| pull requests ever opened | **151** |
| merged (all of them 2026-12-26) | **89** |
| closed without merging | **24** (23 earlier in the phase + `mori-core#1` this cycle) |
| **open now** | **38** |
| … of which drafts | **0** |
| … of which with any review | **0** |
| … based on `main` | **10** |
| … based on `mori/readme-identity` | **22** |
| … based on other feature branches | **6** (the `mori-packaging` chain) |

Open by repository: `mori-packaging` 9; `mori-compositor`, `mori-files`, `mori-framework`, `mori-installer`,
`mori-settings`, `mori-toolkit` 2 each; 22 repositories 1 each (including `mori-os#19`); 7 repositories none.

**The finding that decides most of it:** 28 pull requests point at base branches that never had a pull request
of their own, so they can never be merged into `main` in the order they were written. Twenty-two of the 38 are
`mori/identity-independence` → `mori/readme-identity`: the base branch was **already merged and is spent**, and
content measurement showed 18 of those 22 lose nothing if retargeted at `main`. This is what a stacked-PR
workflow looks like when nobody reviews and nothing is protected.

Recommendations, in the order that costs least:

1. **Retarget or close the 22 `mori/readme-identity`-based pull requests** (a bulk API operation, one measured
   comment each). **Not done here**: 22 repositories' PRs rewritten at once is an irreversible org-wide change
   made on my reading of intent, and it is owner item **O-7**.
2. **Collapse or merge the `mori-packaging` chain** (`#2 → #3 → #4 → #5 → #6 → #7 → #8 → #11`, seven branches,
   8–26 commits each, one entry point). `#11` is the only one that carries the actual packaging work; `#2` is
   red and dirty while gating everything above it.
3. **Fix `main` before anything else merges into it**: `mori-clock`'s red suite (O-2) and the scheduled
   `mori-packaging` arm64 failure (O-1), which is an unreconciled `main` — the `cutefish-computer-use` rename
   exists only on the feature branch.
4. **Protect `main`**, at least in `mori-os` and `mori-packaging` (§12.4). This is cheap and it is the only
   item on this list that prevents the next 89 unreviewed merges from being a problem instead of a policy.
5. **Merge `mori-toolkit#6` and `mori-framework#6`**, or state why the vendored fetches stay unverified: they
   are the fixes for finding S-2, they are green, and they are two of only three PRs in the whole organisation
   whose base is `main` and whose head is measured content this phase needs.
6. **`mori-website#1`** is a design decision, not an engineering gate; it stays with the owner.
7. Leave `mori-compositor#1`, `mori-files#1`, `mori-installer#1`, `mori-settings#1` open: they are the product
   branding wave and four of them **do not merge cleanly**, which means they need rebase work by someone who
   can run the resulting build — not a close.

---

## 8. Pull requests safely merged in Phase 4

**Zero.** The rule for this cycle was: merge a pull request only if it is documentation-only, accurate, has
passing checks, has no review concerns, and targets `main`. Nothing qualified:

- the only documentation-only PR in the inventory (`mori-packaging#6`) does **not** target `main` — it is a
  link in the chain described in §7;
- `mori-os#19` is documentation **and** tooling and is this phase's own record, so merging it would be grading
  my own work; §6 states why it stays open;
- the rest are code against feature branches, red, or unmergeable.

Work was landed by the route the rules do allow: **implementation and documentation commits pushed forward on
`mori-os mori/phase4-implementation`** — `eecc25c` → `1f0412c`, eight commits this cycle
(`a3b6da8` symlink-safe readers plus the fortieth ISO assertion, `4ffe9e8` the disabled-test scanner,
`8c45f81` the pull-request measurement tools, `bc12f36` the static fixes, `c457976` and `ba9050a` and
`4f9e544` documentation and the no-medium boot validation, `1f0412c` this report and the organisation
inspection), pushed forward with the write token, **no force-push, no history rewrite, nothing pushed
directly to `main` in any repository**.

The 89 merges counted in §7 are the organisation's history, not this cycle's action; they happened on
2026-12-26 (`PR-TRIAGE.md` §9).

---

## 9. Pull requests closed, and why

**Closed this cycle: 1.**

| PR | why | the measurement it was closed on |
|---|---|---|
| `mori-core#1` | **content-superseded**, not "stale". Its README work is already on `main` verbatim, and its base branch had no pull request of its own, so nothing above it depended on it closing cleanly. | posted as a comment on the PR: https://github.com/Morii-OS/mori-core/pull/1#issuecomment-8105726684, produced by `scripts/gh/pr-superseded-comment.py` and applied by `scripts/gh/apply-pr-closes.sh` — which now checks the HTTP status of its own write, because an earlier version reported success while the API returned **403** (the read-only token cannot post) |

**Closed earlier in the same phase: 23**, all with a comment stating the measurement
(`PR-TRIAGE.md` §10): 21 × `docs(readme): Mori first, and the provenance written down`
(`mori/readme-identity` → `mori/ci-owns-build`), each closed after proving its README content is on `main`
verbatim **and** that its base branch was already spent; 2 × `docs: present … as a Mori OS project`
(`mori/public-identity` → `main`), which **reverted already-merged identity work** because the branch had been
cut from a stale local `origin/main` — closing them was the fix, merging them would have been the damage.

No pull request was closed for being old, to reduce a count, or to make a dashboard look better. Total
closed-without-merge in the organisation: **24**. **Nothing was deleted** — no repository, branch, tag,
comment, artifact or commit; no history rewritten; nothing archived.

---

## 10. Pull requests still open, and why each one stays

| group | count | why it is still open |
|---|---|---|
| identity wave 2 — head `mori/identity-independence` | **22** (21 repositories + `mori-packaging#8`) | every one of them targets a base branch that has already been merged and spent: 18 are provably content-redundant against `main`, 2 need their base merged first, 2 are already on a merged base (`PR-TRIAGE.md` §5.1). Retargeting them is an org-wide rewrite of other people's pull requests, so it is **O-7**, not an action taken here |
| the `mori-packaging` remainder — `#1, #2, #3, #4, #5, #6, #7, #11` | **8** | seven branches stacked `main` ← `build-name-resolution` ← `boot-splash` ← `packaging-identity` ← `iso-identity` ← `readme-identity` ← `test-status` ← `identity-independence` ← `phase4-package-identity`, with `#2` at the entry point both **red and unmergeable-as-is**. Merging them out of order silently drops commits; the chain is one decision, not eight. `#11` is the Phase 4 packaging work (31 files, +1096/−42) and is held to the same rule as `mori-os#19` |
| CI ownership — `mori-toolkit#6`, `mori-framework#6` | **2** | these are the S-2 fixes (verifiable vendored `fetch-skia.sh` / `fetch-pdfium.sh`), both green against `main`. Left open deliberately: they change **supply-chain behaviour**, which needs the owner's explicit yes rather than a self-merge during validation |
| product branding — `mori-compositor#1`, `mori-files#1`, `mori-installer#1`, `mori-settings#1` | **4** | all four target `main` and **do not merge cleanly**; they need a rebase by someone who can then build the result. Closing them would lose real work, merging them as they stand is not possible |
| release identity — `mori-packaging#1` | — | inside the 8 above; it is the one that changes what an installed system reports (`/etc/mori-release`, the getty banner), and the validated image still lacks it |
| website — `mori-website#1` | **1** | a design decision about the published site, not an engineering gate; `PR-TRIAGE.md` §8 item 6 |
| this phase's own record — `mori-os#19` | **1** | must not merge before Phase 4 acceptance (§6) |
| `mori-clock#3` | — | inside the 22 above; it is also the one with a **failing check**, because the suite it runs is red on `main` (**O-2**) |

22 + 8 + 2 + 4 + 1 + 1 = **38**, with `mori-packaging#1` and `mori-clock#3` counted inside their groups.

---

## 11. Decisions that are still the owner's

| id | decision | what is measured, and what is missing |
|---|---|---|
| **O-1** | **`main`'s scheduled package build is red.** run `52009694475` (2026-12-26T21:15:07Z, `main` @ `16ea4895`) arm64 `could not find Cargo.toml at cutefish-computer-use-1.0~git20261226175508.e6b7586`, amd64 `cancelled`. | Gate A cannot be reported as passed organisation-wide until this is green or the schedule is disabled. Cause known: the rename exists only on `mori/phase4-package-identity` |
| **O-2** | **the failing `mori-clock` test.** | A patch exists locally, is **unpushed**, and cannot be built here (no Qt 6.8 dev env). Either accept it into a branch that has CI, or record the failure as known-failing with a comment in the test |
| **O-3** | **`cutefish-ghostty-vt`'s three zig `failed command:` lines** in pass 5 of the package build. | Upstream test-suite noise inside a vendored build; deciding whether to suppress, patch or document it is a packaging-policy call |
| **O-4** | **licences.** `mori-screenshot`, `mori-documentation`, `mori-website` have no licence statement anywhere; `mori-packaging` has 26 `debian/copyright` files and deliberately no `LICENSE`; `mori-wallpapers` is `NOASSERTION` | Phase 4 cannot choose a licence for somebody else's work. `docs/LICENCES.md` records what is missing |
| **O-5** | **the parked Phase 3.5 fetch-hardening stashes** (`mori-toolkit#6`, `mori-framework#6` are their surviving form) | either finish them or delete the stashes; both are outside a validation cycle |
| **O-6** | **no branch in the organisation is protected** — `main` in all 30 repositories answers `404 Branch not protected` (§12.4) | whether to add required reviews / required status checks, and to which repositories. 22 of the 38 open PRs would need their chains reordered if `main` is protected in the identity-wave repositories |
| **O-7** | **retarget or close the 22 `mori/readme-identity`-based pull requests** | measured safe for 18; still an org-wide rewrite of other people's pull requests |
| **O-8** | **a read-only token is embedded in a clone's remote URL** (`/root/p4/ws2/packaging/debian/cutefish-desktop`, origin) | it is **not printed** in any log or document here. It needs rotating and every clone/workflow carrying it updated. Treat as live until rotated |
| **O-9** | **the three sandbox-only commits** in `mori-packaging` (`2f47f3c`, `63b7212`, `e130907`; local head `e130907` vs remote `581b75a`) | push them into `#11` or accept that they exist only here. They are not reproduced anywhere permanent |
| **O-10** | **the polkit default** (S-1 / KI-1) and **the installer's D-Bus/`bootloader-id` strings** (KI-4, KI-5) | changing either changes what an existing installation does; each deserves its own validation run, not a drive-by edit during this one |
| **O-11** | **`mori-os#19`** — merge after acceptance, then rebuild the image from the merged `main` and re-run the journeys | the record and the artifact are not yet the same tree |

Also for the record, not decisions: CI run `51954960738`'s amd64 job was cancelled **from outside** the
workflow (nothing in the workflow can cancel it — the only concurrency block is run-level with
`cancel-in-progress: false`), so it is attributed to nobody rather than counted as a build failure.

---

## 12. Organisation inspection

Everything in this section was read from the GitHub API on 2026-12-27; the raw tables are
`/data/mori-p4/logs/org-repos-final.tsv`, `org-readmes.tsv`, `org-protection.tsv`, `org-workflows.tsv`,
`org-lastruns.tsv`, `org-pr-states.tsv`.

### 12.1 Descriptions

**30 of 30 repositories have a description; none is empty; none is archived; none is misleading.** Fifteen
say `Based on Cutefish OS <component>`; `.github` describes the shared build recipe; `mori-display-manager`
uses its description to explain a name it did **not** change ("Package and binary stay named `cutefish-dm`,
because that is …"); `mori-documentation` and `mori-screenshot` say they are reserved, which is true —
`mori-screenshot` has no screenshot application in the image, capture lives in the compositor. `mori-os`'s
description is the only one that names both Debian and the Cutefish derivation. No change needed; no cosmetic
rewording was attempted.

### 12.2 Default branches

**`main` in all 30 repositories** — no `master`, no split convention, no repository whose default branch
points at a feature branch. This is the one part of the organisation that is already consistent.

### 12.3 READMEs

**30 of 30 exist and 30 of 30 open with a Mori-titled first line** — no `# Mori OS — formerly …`, no
`Cutefish` in a first line:

```
.github → "# Mori OS — organisation defaults"      mori-os → "# Mori OS"
mori-packaging → "# Mori packaging"                mori-website → "# The Mori OS website"
```

Across all 30 READMEs: **500** mentions of `mori`, **147** of `cutefish`. Two READMEs never say `cutefish` at
all (`.github`, and `mori-boot-theme` — the one component written for Mori rather than migrated). The highest
counts are in `mori-packaging` (26) and `mori-display-manager` (11), and spot-reading both line by line shows
they are **technical names, not branding**: `debian/cutefish-desktop/debian/os-release` with `ID=cutefish`,
`cutefish-dm` as executable, unit, greeter user and config path, `Session=cutefish-wayland`, upstream
attribution URLs. That is the correct kind of mention. The inaccurate ones were fixed earlier in the phase by
the merges that now make up the 89.

### 12.4 Branch protection — the finding that was previously reported wrongly

`GET /repos/Morii-OS/<repo>/branches/main/protection`, for all 30 repositories, with both credentials:

| token | answer, all 30 |
|---|---|
| `GH_TOKEN` (read-only) | **HTTP 403** |
| `MoriCL` (push) | **HTTP 404 `Branch not protected`** |

**Nothing is protected, anywhere.** No required review, no required status check, no signed-commit rule, no
restriction on pushing to `main` — and 89 merges happened on a single day. This is why §6 keeps `mori-os#19`
open, and why §12.6's `mori-packaging#2` being able to gate nine pull requests is a convention rather than an
enforcement.

An earlier draft of this report, and of `PHASE4-QUALITY-REPORT.md` §5, recorded this as **not-tested /
unknown** on the strength of the 403. That was wrong, and the error is worth keeping in the record rather than
deleting: **a question asked with a credential that cannot answer it is a measurement of the credential, not
of the system.** Phase 3.5 had measured this same endpoint with the writable token and recorded the same
answer for all 29 then-existing repositories — `404 "Branch not protected"`, `PHASE35-FINAL-EXECUTION-REPORT.md`
§13 with its `branch-protection.tsv` — so the Phase 4 re-measurement did not contradict history, it contradicted
its own draft. Same class of error as the identity scan in `PHASE4-QUALITY-REPORT.md` §3.5, where failing to
source the credentials before running changed the reported totals from `221 ok / 3 notes` to `165 ok / 31 notes`.

### 12.5 GitHub Actions workflows

**28 workflow files across 26 repositories**; **4 repositories have none**: `mori-computer-use`,
`mori-documentation`, `mori-screenshot`, `mori-webkit`.

| workflow | where | what it does | state measured now |
|---|---|---|---|
| `build-component.yml` | `.github` | **the** reusable build: every component delegates to it, so a fix to how Mori compiles lands once and reaches all of them. Explicitly derived in structure from upstream's reusable build, GPL-3.0-or-later | called by 21 of the 22 component repositories; the identity wave's `mori/ci-owns-build` PRs were exactly this change |
| `build.yml` | 22 component repositories | **21 of them are a three-line `uses: Morii-OS/.github…` call** plus `with: dependencies:`; only `mori-boot-theme` still carries its own recipe, because it validates Plymouth and GRUB artwork rather than compiling a component | runs on `push` to `main`, `pull_request`, `workflow_dispatch` |
| `build.yml`, `iso.yml`, `pages.yml` | `mori-packaging` | packages, ISO, and the thing described below | `Build packages`: **12 runs**, of which run 11 `success` and run 12 `failure` (O-1); `Build ISO`: **5 runs, all success**; `Publish pages`: **0 runs ever** |
| `docs-check.yml` | `mori-os` | runs `scripts/check-docs.sh` — the only gate `mori-os` has, since it holds no code | 5 most-recent runs all success, including `mori-os#19`'s head |
| `deploy.yml` | `mori-website` | builds and publishes the site to GitHub Pages | Pages is live: `https://morii-os.github.io/mori-website/` returns **HTTP 200, 32,324 bytes**; build_type `workflow`, https enforced |

**`mori-packaging/.github/workflows/pages.yml` cannot do what its name says.** It is named *Publish pages*
and contains no Pages step: it syncs `web/` to a Cloudflare R2 **bucket named `cutefish-deb`**, and it
`exit 0`s with "R2 is not configured; skipping" when secrets are absent. Measured: **the repository has zero
Actions secrets configured**, **has no GitHub Pages site** (`GET /repos/Morii-OS/mori-packaging/pages` → 404),
and **this workflow has never run** (`total_count: 0` for workflow id `467188870`). It is dead weight with a
misleading name, and a reader who assumes it publishes something would be wrong. It is reported, not deleted:
deleting a workflow is the kind of destructive org change this phase was told not to make.

One reading trap found while collecting the run table, recorded because it nearly produced a false finding:
run `12` lists a job named `Install ${{ matrix.arch }}`, unexpanded, where run `11` lists `Install amd64` and
`Install arm64`. That is not two job definitions — `install` declares a correct matrix and `needs: repository`,
and `repository` was skipped in run 12, so the matrix never expanded. **Count a job as having run only when
its status is `completed` and its conclusion is not `skipped`**, never from the presence of a name
(`PHASE4-PACKAGING-INDEPENDENCE.md` §6).

### 12.6 Open pull requests

§7. Two structural facts worth adding there: **no pull request in the organisation has any review at all**
(0 of 38), and **28 of 38 point at base branches that never had a pull request of their own**, which is why
`mori-packaging`'s chain has nine open PRs on seven branches with one entry point.

### 12.7 Duplicate and obsolete documentation

`mori-os` tracks **37 Markdown documents**, 28 at the root and 9 under `docs/`. They are not duplicated in
substance — the phase logs (`PHASE2`, `PHASE3`, `PHASE35`), the identity report, the package migration plan
and the Phase 4 set each answer a different question — but three real problems were found:

1. **The Phase 4 record was unreachable.** `README.md`'s documentation table and `docs/README.md`'s index
   linked the Phase 2/3/3.5 logs and `docs/PHASE4-BLUEPRINT.md`, and **nothing else**: none of the nine
   `PHASE4-*.md` documents nor `PR-TRIAGE.md` was linked from any index. A reader — or the identity report's
   own claim that documents "are reachable from the index rather than only from a `git ls`" — was false for
   everything this phase wrote. **Fixed in this commit**: `README.md` now carries a Phase 4 final-report row
   and a row for the nine-document set, and `docs/README.md` points at the executed record.
2. **`docs/PHASE4-BLUEPRINT.md` is a plan that the phase ran past.** It is kept — it is the merge order and
   the rollback procedures someone needs when the chain in §7 is executed — but its index entry now says it is
   the plan written *before* Phase 4 and that where it and the root set disagree, the root set is the one that
   has been booted. Left as it was, it was the only Phase 4 document a newcomer would find.
3. **Three documents answer "what is Mori's identity status?" and none says which is current**:
   `MIGRATION_STATUS.md` (2026-12-24), `MORI-IDENTITY-INDEPENDENCE-REPORT.md` (2026-12-26) and
   `PACKAGE_IDENTITY_MIGRATION.md` (2026-12-26). They are complementary, not redundant — status, inventory,
   plan — but `MIGRATION_STATUS.md` predates the merges its own successors describe, so it now reads as a
   stale claim unless pointed at the newer pair. Not rewritten here: a status document is a dated record, and
   editing a record to match today is how a log becomes fiction. The fix is the index rows above plus the
   `PHASE4-FINAL-REPORT.md` status line.

No README was rewritten for style. No document was deleted.

### 12.8 Inconsistent Mori branding — what is still upstream-named, and why each one is left

| what | where | status |
|---|---|---|
| 17 installed binary packages named `cutefish-*` (and 18 *package names* on the medium by `check-iso.sh`'s count) | the installed system and the live image | **transitional by design** — wave 1 of the rename moves five binaries; the rest follow with the source-name waves. Renaming them inside a validation cycle would change a validated artifact for no test gain |
| D-Bus services and interfaces `org.cutefish.*` | `mori-core`, `mori-installer`, `mori-settings`, the session | a **protocol**, not branding. Reported as notes by the identity checker (3 notes, 0 errors), never as errors |
| `cutefish::` C++ namespace, `cutefish_*` Wayland extensions, GSettings schemas | toolkit, compositor | software interfaces; renaming one is a release with compatibility windows in both directions |
| `Theme::iconTheme` default `"Cutefish"`, `/usr/share/icons/Cutefish` | `mori-toolkit`, and **confirmed present in the delivered image's file list** | deliberately not renamed; it is a path other software names, five repositories read it, and `Appearance/IconTheme` stores it as a value |
| `--bootloader-id=debian` | `mori-installer/daemon/installjob.cpp:499` | a **product string** visible in the firmware boot manager (Boot0008 "debian"); recorded as KI-5 with its line number, not patched, because changing a bootloader id changes what an existing installation boots from |
| `/etc/os-release.debian`, `ID=debian` inside it | the installed system | on purpose: it preserves the base distribution's data while `/etc/os-release` points at Mori's file |
| the R2 bucket name `cutefish-deb` in `mori-packaging/pages.yml` | a workflow that has never run | reported in §12.5, not renamed |
| 4 repositories with no CI, 3 with no licence, 11 with no tests | §12.5, Gate C, §5 | the actual open gaps. They are gaps, not branding |

---

## 13. What this does not license anyone to say

- Not **"Mori OS 1.0"**, and not a release: the image is a development and validation artifact, unsigned,
  unpublished, with no download URL and no announcement.
- Not **"the installer is secure"**: its polkit action lets any active local session erase disks
  unauthenticated (S-1), and that is the shipped state of this image.
- Not **"booted on hardware"**, "fast", or any timing claim: everything ran under TCG because nested
  virtualisation is unavailable, and no wall-clock number here describes a real machine.
- Not **"login works"**: the journeys ran under harness autologin. A password at the greeter is unproven,
  and an installed Mori system with no `console=` and no sshd is silent to a headless operator (KI-16).
- Not **"BIOS-bootable"**, **"arm64"**, **"encrypted"** or **"upgradable"**: hybrid metadata was read, never
  booted; no arm64 medium exists; LUKS2 was not exercised; nothing has been upgraded.
- Not **"the test suite covers Mori"**: 2,452 tests were collected and 11 repositories contributed none.
- Not **"the organisation's builds are green"**: `main`'s scheduled package build is red (O-1) and
  `mori-clock`'s suite is red on `main` (O-2).
- Not **"the pull requests are triaged"**: 38 are open, 0 reviewed, 28 blocked on base branches that never
  existed as pull requests, and the merge/closed decisions still owed are listed in §11.
- Not **"Phase 4 is accepted"**. It is complete; the gates say what is open.

---

## 14. The artifacts

Nine files for this phase, all under `/root/p4/archives/iso-20261226180943/`, all delivered:

| artifact | what it is |
|---|---|
| `mori-os-validation.iso` | the image (1,667,891,200 bytes) |
| `mori-os-validation.iso.sha256`, `artifacts/mori-os-validation.sha256` | its checksum, twice — next to the image and inside the artifact set |
| `artifacts/package-manifest.tsv` | 983 packages + header, with `built_by_mori` per row (25 yes) |
| `artifacts/source-provenance.tsv` | 27 rows / 25 sources, upstream tarballs and their SHA-256 |
| `artifacts/mori-os-validation-build.log` | the build, 8,522 lines |
| `artifacts/dependency-report.md` | 4,094 relations, 0 unsatisfied, 33 virtual-only, and the `Provides:`-has-no-version limit stated |
| `artifacts/mori-os-validation-iso-validation.txt` | the **40/0** assertion run against the delivered image (`…-iso-validation-build.txt` keeps the original 39/0 run) |
| `artifacts/mori-os-validation-vm-installation.md` | the installation and the four boots of the installed disk: machine, timeline, harness footprint, readings, negative controls, and what was not established |
| `artifacts/mori-os-validation-known-issues.md` | **KI-1 … KI-16**, split into defects, gaps, non-defects, harness blind spots and owner decisions |

Supporting files, not part of the nine: `artifacts/mori-os-validation-dpkg-status` (929,208 bytes — the
package database inside the image, which is what `dependency-report.md` was computed from) and
`artifacts/mori-os-validation-file-list.txt` (59,151 paths).

Logs and measurement tables live under `/data/mori-p4/` (`logs/`, `vm/`, `test-counts.tsv`) on the build host.
They are **not** permanent: this sandbox is the only place they exist. Anything that must survive this phase
survives in a committed document or in the artifact directory, which is why every claim above carries the
path it came from.
