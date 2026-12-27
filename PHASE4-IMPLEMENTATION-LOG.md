# Phase 4 — Implementation log

What was run, in the order it was run, with the output that mattered. This is the file to
read if a claim elsewhere in Phase 4 needs to be checked: every number in the other
documents is either reproduced here or linked to the command that produced it.

Times are UTC on the build host. The build host is the Qoder cloud sandbox described in
`PHASE4-ARCHITECTURE.md` §2; the chroot is `/data/mori-p4/chroot/trixie`.

## 2026-12-26 — recovery, then the first measured facts

**Environment, measured rather than assumed.** 4 vCPUs, 7 935 MB of memory, a 30 GB overlay
with 22 GB free, Ubuntu 22.04.5 (jammy) on a 5.10.134 lifsea8 kernel, git 2.34.1, QEMU
`1:6.2+dfsg-2ubuntu6.32`.

- `/dev/kvm` does not exist. `grep -c -E '(vmx|svm)' /proc/cpuinfo` returns `0` while the
  `hypervisor` flag is present, so this machine is itself a guest with no exposed
  virtualisation extension. Every VM in this phase therefore runs under TCG.
- `losetup -f --show <file>` returns `failed to set up loop device: No such file or
  directory`, and `modprobe loop` returns `Module loop not found`. A loop-mounted ISO cannot
  be inspected here. `live-build`, `mksquashfs`, `xorriso` and `debootstrap` are present on
  the host, so an image can be *built*; `genimage`-style mount checks cannot be run on it.
- The host had no `apt-utils`, hence no `apt-ftparchive`, which the migration test needs to
  write `Release` files. `apt-utils 2.4.15ubuntu0.1` was installed on the **host** only; the
  chroot keeps only `dpkg-scanpackages`, because installing there would take the dpkg lock
  the build holds.

**Two defects found by reading, before anything was run.**

1. `mori-packaging/.github/workflows/build.yml` on `main` fetches
   `https://github.com/cutefishos/$project.git`, sets `BUCKET: cutefish-deb` and publishes to
   `https://download.cutefish.org/debian`. Mori's own CI was building upstream Cutefish code.
   This is what the M2 gate is about, and `identity-scan.sh` now fails on it — see
   `PHASE4-PACKAGING-INDEPENDENCE.md` §4.
2. `git 2.34.1` treats `--cone` as the first sparse-checkout pattern, so a Skia checkout
   completed with exit status 0 while `BUILD.gn` was missing. The failure was in the checkout,
   not the build, and nothing reported it. Fixed by merged PR #3.

## 2026-12-26 — M1 baseline build

`debootstrap` of trixie into `/data/mori-p4/chroot/trixie` (`/data/mori-p4/logs/debootstrap.log`),
then the first full pass:

```
/root/bin/p4-chroot.sh /bin/bash -c \
  "cd /work/ws/packaging && ./debian/build.sh --install --snapshot --build 20261226114726"
```

Log: `/data/mori-p4/logs/build-all-1.log`, build id `20261226114726`. It stopped after one
project. The end of the failure is in the log, not inferred:

```
CMake Error at cmake/Skia.cmake:7 (message):
  Skia is missing; run scripts/fetch-skia.sh
-- Configuring incomplete, errors occurred!
dh_auto_configure: error: … cmake … returned exit code 1
dpkg-buildpackage: error: debian/rules binary subprocess returned exit status 2
```

That is the visible consequence of the sparse-checkout defect above: `fetch-skia.sh` reported
success while checking out a tree with no `BUILD.gn`. After the fetch was made verifiable, the
second pass ran:

```
/root/bin/p4-chroot.sh /bin/bash -c \
  "cd /work/ws/packaging && ./debian/build.sh --install --snapshot --build 20261226115251 --skip cutefish-webkit"
```

Log: `/data/mori-p4/logs/build-all-2.log`, build id `20261226115251`, 24 projects.

## 2026-12-26 — mori-toolkit CI failure, read from the log rather than guessed

Run 51944478264, job 160602261900, step 10. The real error, not a paraphrase:

```
tests/theme_token_test.cpp:74:61: error: macro "EXPECT_GE" requires 2 arguments, but only 1 given
tests/theme_token_test.cpp:80:61: error: macro "EXPECT_GE" requires 2 arguments, but only 1 given
tests/theme_token_test.cpp:74:61: error: 'EXPECT_GE' was not declared in this scope
ninja: build stopped
```

The test passed `pair.required`; the struct field is `floor` (`mori-toolkit/src/ui/theme.h`).
A first fix attempt used the wrong member name and was caught the same way.

The same reading found a second, genuine failure: `MetricScaleIsMonotonic` asserted
`EXPECT_LT(hugeRadius, windowRadius)` while both are `14` in `src/ui/theme.h:28-32`. That is a
test that was wrong about the design, not a design that was wrong — the radii are intentionally
equal at the top of the scale. The assertion became `EXPECT_GE(windowRadius, hugeRadius)`.

Contrast was then computed for all 16 text/accent pairs instead of asserted:

- light: 12.02, 12.77, 10.69, 5.57, 5.91, 4.95, 5.17, 4.19
- dark: 15.50, 14.12, 12.19, 6.73, 6.13, 5.29, 7.49, 5.54
- white on the dark accent: 2.54, which is why `readableTextOn()` exists
- all 9 accents reach ≥ 1.5 against both backgrounds, and each carries a label colour ≥ 4.5

Commit `b2626a7` on `mori/phase4-design-tokens` (PR #7). Verified locally before pushing:

```
g++ -fsyntax-only -std=c++20 -I src -I /data/mori-p4/chroot/trixie/work/repos/mori-webkit/Source/ThirdParty/gtest/include \
  tests/theme_token_test.cpp
```

four errors before the fix, none after — the same count CI reported.

## 2026-12-26 — M2 packaging: the rename already on disk was not safe

`/root/p4/edit/mori-packaging` had a half-finished rename. What was wrong, and how it was
measured rather than argued:

- Only column A existed — `Provides`/`Breaks`/`Replaces` on the new package — with no
  transitional package, so `apt-get dist-upgrade` would migrate nothing.
- The bound `Breaks: cutefish-x (<< 1.1)` was wrong in a way only visible once the version
  scheme is read: every published build is `1.0~git<stamp>` and a new build is
  `1.1~git<stamp>`, and `~` sorts *before* the empty string, so `1.1~git…` does **not** satisfy
  `<< 1.1`. The old package would break the transitional that was meant to replace it, against
  itself. Bounds became `1.0.9`.
- Fields had been appended after the first line of `Description:`, which Debian reads as
  description text, not as control fields.
- `dpkg-divert` permits exactly one owner of a diverted path. Reproduced on a scratch root with
  `--instdir`/`--admindir`:

  ```
  dpkg-divert: error: 'diversion of /usr/lib/os-release to /usr/lib/os-release.debian
  by mori-release' clashes with '... by cutefish-release'
  ```

  so `mori-release.preinst` must release the previous owner's divert before adding its own.

Commits: `d934fc7` (the rename, applied by `debian/ci/apply-wave1-rename.py`), `1db385c`
(`identity-scan.sh`, `rename-static-check.sh`, the new `identity` CI job), `2c447ee`
(`migration-test.sh`). Pushed as PR #11 on top of `mori/identity-independence` (PR #8, tip
`35b3f67`), which already contains PRs #1–#7.

`rename-static-check.sh` was proven by three negative cases — an un-renamed tree, a tree with
only the real stanzas and no transitionals, and a stale `cutefish-icon-theme.install` file —
each of which it rejects with exit 1, and the corrected tree, which it accepts with exit 0.
`identity-scan.sh` was proven the same way: it exits 1 on `origin/main`'s `build.yml` (naming
`cutefish-deb`, `download.cutefish.org/debian` and three `github.com/cutefishos` fetches) and
exits 0 on this branch, reporting `ok 24 projects in project-map resolve under the Morii-OS
organisation`. Writing it surfaced four bugs in the scanner itself, listed in
`PHASE4-PACKAGING-INDEPENDENCE.md` §4.

## 2026-12-26 — pass 2 of the package build, and the M3 accent list

Build id `20261226115251`, log `/data/mori-p4/logs/build-all-2.log`, 24 projects with
`cutefish-webkit` skipped. This pass produces the **old-name archive** the migration test
upgrades from.

M3 closed the accent drift found while reading `mori-settings`:

- `mori-settings/src/pages/appearance/appearancepage.cpp:35` kept its own list of seven
  accents starting at blue, while the setting's index and the toolkit's watcher use
  `accent::all`, nine entries starting at sage. Clicking the first swatch asked for sage and
  showed blue.
- `mori-toolkit/src/ui/appearance.cpp` kept a third copy — and its comment asserted the
  Settings list was the toolkit's, which was false when written.

Both copies are gone; `accent::all` in `src/ui/theme.h` is the only list. Commit `32649e2`
(mori-toolkit PR #7), commit `6eb905d` (mori-settings PR #7). Verified with
`g++ -fsyntax-only -std=c++20` inside the chroot against the branch headers, and the same
command was made to fail by replacing `accent::all` with a symbol that does not exist, so the
clean result is evidence rather than luck. CI run 11 (mori-toolkit `32649e2`) and run 11
(mori-settings `6eb905d`) were in progress at the time of writing.

## 2026-12-26 — M4 runtime identity

Five repositories carry the visible-name fixes, each on its own branch with its own PR:

| repository | commit | what was actually broken |
| --- | --- | --- |
| mori-display-manager | `3cdf1c8` (PR #5) | the greeter's default session was a single hard-coded name; `Config::resolveDefaultSession()` now prefers `mori-wayland` and falls back |
| mori-compositor | `6e0241f` (PR #7), `eb37fff` (PR #8) | the compositor answered `_NET_WM_NAME` and `GetServerInformation` as Cutefish, so any client that asks is told the wrong product name |
| mori-settings | `7b38eee` (PR #7) | the About page painted the literal string "Cutefish" in `0x3385FF` two lines below a line that said "Running on Mori OS" |
| mori-core | `d445ee1` (PR #7) | the lid-close sleep inhibitor identified itself to logind as Cutefish |
| mori-installer | `39292ec` (pushed, PR pending) | the installer named the GPT disk and the filesystem label after the old product |

The installer change was checked before being made: `mori-installer/src/core/plan.cpp:25` writes
`UUID=` into `fstab`, and nothing in `layout.cpp` reads a filesystem label back, so renaming the
label cannot break a boot.

The installer PR #8 went through the same correction as the compositor. Its CI run 15 failed
`KeepAwake.holdsSleepIdleAndTheLidUntilReleased` because `daemon/keepawake.cpp:42` now inhibits as
"Mori Installer" while `tests/keepawake_test.cpp:107` still expected "Cutefish Installer". `132aa49`
fixed the test expectation and also the one other place the old button label was still asserted —
`tests/capture.cpp:283`, the row-width guard, now measures `Try Mori`, which is what
`src/installerwindow.cpp:313` sets; the row that binds in that guard is "Partition Manually" and
"Erase Disk and Install", so the shorter string loses no coverage. Run 16 succeeded, 43/43 tests,
and PR #8 merged as `3acccf3`.

## 2026-12-26 — what the package builds actually tested

`cutefish-ghostty-vt`'s build log carries six `failed command:` lines from
`zig build test-lib-vt` — shards of `ghostty-vt-test` and `ghostty-vt-c-test` — while the package
built and installed. Read alone that looks like a passing build over failing tests, which Gate B
does not allow. It is not:

- `Maker.zig:3359` prints `failed command: ` only on the path that reports a *failing* step, and it
  first prints one `error:` line per error message (`Maker.zig:3337-3353`). The log has no `error:`
  line and no `Build Summary` failure.
- `Maker/Step/Run.zig:2691` says the field is set unconditionally: "We have to set the failed
  command here regardless of whether this function returns an error because only after this
  function returns does the logic determine whether the child process termination was success or
  failure."
- Upstream says so outright, in `src/lib_vt.zig:550` and `src/main.zig:30`, in the `test {}` block
  of the very suites being run: "Zig 0.16.0 has made test logging more strict. Now, *anything*
  that gets printed to stderr results in a 'failed command' message, even if the tests ultimately
  passed." Those tests deliberately exercise error paths, and the `(warn)` lines above each message
  are that stderr.
- The recipe is `$(ZIG) build test-lib-vt …` with no leading `-`, and `make` continued to
  `dh_prep` without an `Error N`, so it exited 0.

No test was skipped or disabled by Mori: `override_dh_auto_test` runs, and `DEB_BUILD_OPTIONS` was
not set to `nocheck`. The exit status of the step is measured directly in
`/root/bin/p4-ghostty-repro.sh` rather than only argued from the source.

`debian/ci/test-status.sh`, run over the whole packaging tree, is what says plainly how little a
green package build proves: 16 projects are configured `-DBUILD_TESTING=OFF`, `cutefish-webkit`
empties its test step outright, 6 have no test override at all, and only
`cutefish-computer-use`, `cutefish-ghostty-vt` and `qt-plugins` run tests during the package
build. The suites themselves run in each component's own pipeline.

## 2026-12-26 — the automated-test baseline, counted

`/root/bin/p4-test-counts.sh` reads the latest completed `main` run of every repository in the
organisation out of its CI log (`/data/mori-p4/test-counts.tsv`, logs under
`/data/mori-p4/logs/ci`). Actual counts, 29 repositories:

```
TOTALS repos=29 tests=2452 passed=2451 failed=1
```

The one failure is pre-existing on `mori-clock` `main` at `b158f8b` (run `51920705056`), not
something this phase introduced:

```
/__w/mori-clock/mori-clock/src/mori-clock/tests/layout/fit_test.cpp:135: Failure
add city: "Wczoraj, -15:30 GODZ." needs 123x14 in 120 of 290.0,25.0 120.0x15.0
```

— a Polish string that overflows a 120 px slot by 3 px. It is carried into the known-issues list as
a baseline defect with the run id that shows it. Repositories with no CTest suite at all report
`total=0`: `mori-boot-theme`, `mori-icon-theme`, `mori-os`, `mori-packaging`, `mori-wallpapers`.

## 2026-12-26 — M2 closed: the migration test ran, and corrected two checks that had never run

`/root/bin/p4-compose.sh 20261226115251 20261226134017` built both apt archives under
`/root/p4/archives/mig` and executed both halves of the migration test against a real Debian 13
chroot (`/data/mori-p4/chroot/mig`). The run log is
`/data/mori-p4/logs/migration-3.log`; the two prior runs are also kept.

**`rename-parity.sh` was wrong in two ways and both were caught by running it.** The first run
(`migration-1.log`) reported `FAIL cutefish-icon-theme -> mori-icon-theme: one of the two ships no
/usr/share/doc/…` — while both packages *did* ship it. The cause: `docdir()` piped `dpkg-deb` into
`grep -q`; grep stopped reading at its first match, dpkg-deb died of SIGPIPE, and pipefail turned
that into a failed test. The second run (`migration-2.log`) was green on parity — all five pairs —
but the icon-theme comparison passed for the wrong reason: `dpkg-deb -c` prints symlinks as
"`<mode> <owner> <size> <date> ./path -> target`", so the naive `awk '{print $NF}'` used the link's
*target* as its path. The package installs 2299 entries of which 1438 are symlinks; the last-field
reading collapses them to 1273 distinct lines, meaning about 1025 installed paths the check could
not see. Both bugs are the script's, not the packaging's.

Commit `f2c53a4` fixed both: `paths()` reads symlink lines as `path -> target` (the file-mode field
distinguishes a symlink); `normalize()` and `docdir()` operate on a captured variable rather than a
pipeline, so no pipefail hazard remains. Five negative cases were proven before the run: a payload
`.so` removed, a doc directory absent from both packages, an extra file added under the new doc
directory, a doc directory absent from the new package only, and one symlink installed at a
different path. That last case passes under the old `$NF` code and fails under `f2c53a4`, which is
the whole point of the change.

**`upgrade-check.sh` made two claims it could not support.** The old step-3 assertions — `FAIL
cutefish-desktop is gone`, `FAIL cutefish-release is gone`, `FAIL cutefish-icon-theme is gone` —
contradicted the packaging design: a transitional is installed on purpose, and `cutefish-settings`
at 1.0 is exactly the kind of package Mori did not rebuild that still `Depends: cutefish-icon-theme`
by name. The old step-4 probe used `dpkg-buildpackage`, which needs `build-essential`, which the
plain Debian 13 test system does not carry, so the run stopped at "unmet build dependencies" before
exercising any resolution.

Commit `48dc36e` replaced both. Steps 3 to 5 now assert — for each pair in `rename-pairs.txt` — that
the old name survived as a stand-in (installed, section `oldlibs`, same version as its Mori
counterpart, `Depends` on it, zero files outside its doc directory) while the Mori name owns the
payload, that `/usr/lib/os-release` reads `ID=mori` and the divert is owned by `mori-release` alone,
that the probe resolves through the Mori package without the old payload returning, and that
`apt-get autoremove` actually removes the stand-ins (`cutefish-wallpapers` stays because the
`cutefish-settings` package in the test archive still names it; this is the correct result and the
reason is recorded). The final run reports **19 assertions, 19 ok, 0 failed**.

## Validating an image and an installer with no mount and no display

Two more tools were needed before a VM run could mean anything, and both had to be shown capable of
failing before they were trusted to pass.

`scripts/vm/check-iso.sh` (`04e74c9`) validates an ISO on a host where **loop devices do not work at
all** — `losetup` fails with "failed to set up loop device: No such file or directory" and the module
is absent, so `mount`, `kpartx`, `fsck` and `qemu-nbd` are all closed. It reads what can be read
without a block layer: file size, the `55aa` boot signature at offset 510, the Volume Identifier,
Publisher and Volume Set Identifier at their fixed Primary Volume Descriptor offsets via `dd`, the
El Torito boot info through `xorriso -report_el_torito as_mkisofs`, the file tree through
`xorriso -osirrox on -extract`, the isolinux and grub append lines for `boot=live`,
`username=mori`, `hostname=mori`, `splash`, and the root filesystem by extracting
`live/filesystem.squashfs` and asking `unsquashfs` — which also yields the honest package manifest,
derived from `/var/lib/dpkg/status` rather than from the list the build hoped to install. It was
proven against a synthetic image: **29 ok, 7 failures, and every failure a property the synthetic
image genuinely lacks** — it is 387 kB rather than a desktop, it carries no El Torito boot catalogue,
no `/EFI` directory and no EFI loader, its dpkg database has no packages in it, and because it was
written by `xorriso` directly rather than by live-build it has no `-application_id` (read back as
`none`) and its preparer is xorriso's own version string. Two of those seven failures appeared only
after the offsets were corrected, which is the point of measuring them: the same image that the old
offsets passed now fails, because the old offsets were reading padding. The volume identifier and
publisher still match, the MBR boot signature is still found at offset 510, both boot append lines
carry all four options and name no cutefish, and the squashfs paths inside the image match what a
Mori system is expected to contain. Running it also taught three `xorriso` behaviours that are now written into the script:
`-osirrox on` is required before any extraction, `-extract` needs a destination *file* rather than a
directory, and `-find` quotes its output, which is why every path read from it goes through
`unquote`.

`scripts/vm/install-in-guest.sh` drives the installer over its D-Bus interface from the serial
console, because Mori's installer has no command line and is not being given one. `PHASE4-VM-VALIDATION.md`
§4 records the encoding table and the two read-only probes; what belongs in this log is the shape of
the mistake it avoids. `busctl` does **not** take length-prefixed strings, and a variant inside an
`a{sv}` must be introduced by `v` followed by its signature — the forms `1 s 4 disk s 3 vda` and
`1 disk s vda` both fail with `Failed to create bus message: Invalid argument`, and none of that is
obvious from any of the examples that are easy to find. The values are put in a bash array rather
than returned through a command substitution for a second reason: a substitution re-splits words, so
the full name `Mori Tester` would have become two bus arguments and the service would have answered
`Incomplete options`, which reads like a product bug and is not one.

`scripts/vm/test-install-harness.sh` with `scripts/vm/fake-installer-service.py` runs that harness
against a stand-in service on a private bus in three modes, and all three pass: `ok` proves 21 option
values arrived as strings across three calls and that `Progress`/`Finished` were captured from the
bus; `incomplete` and `nooffer` prove the script stops, and stops in the right place, when the service
disagrees. The `ok` run ends in a failure — `no installed system: the disk carries no partition
labelled Mori` — which is the only honest result for a test that installed nothing, and writing it
that way is what keeps the pass from meaning more than it does.

Four early guards in the same script were exercised one at a time and produced their own messages: no
`busctl`, no live medium, no squashfs, not a block device. One of the harness's own bugs was found
this way: it picked the first disk `lsblk` reported, which on this host is a zero-length `zram0`, and
the test then "failed" for the size guard rather than for anything it was meant to measure.

`scripts/iso/image-manifest.py` reads the package database out of the squashfs and writes three
artifacts from it: the manifest, a source provenance table, and a dependency check. Two defects were
found while proving it, both of the "right answer for the wrong reason" kind, and both would have
made the delivered reports wrong rather than merely incomplete.

1. Every control paragraph in a dpkg status file was counted as installed, including the ones whose
   `Status:` says `deinstall ok config-files`. On the migration system that reported **1666 packages
   where 833 are installed** — a manifest that is exactly twice the truth, and a dependency report
   built from relations the shipped system does not have.
2. `Depends: a | b | c` was flattened into three independent requirements, so each unused alternative
   was reported as a missing package. `fontconfig-config` alone produced six false failures. Relations
   are now kept as lists of alternatives and pass when any one alternative is satisfied.

The same run also showed why `built_by_mori` is derived from the published `Packages` index by
name *and* version rather than from the package name: pointed at an index from a different build the
count is 0, and pointed at an empty index it is 0, which is the negative control that proves the
column measures the archive rather than the naming scheme.

Controls that were run, each against a fixture built to fail:

- `Depends: nonexistent-mori-pkg` → `MISSING`
- `Depends: base-passwd (>= 99.0)` with 3.6.7 installed → `UNSATISFIED`; the same pair at `>= 3.0` → pass
- `Depends: fonts-croscore | fonts-liberation | fonts-noto` with only `fonts-liberation` installed → pass
- `Status: deinstall ok config-files` → excluded from both the manifest and the dependency count
- versioned dependency met only by an unversioned `Provides:` → reported separately as *not verifiable
  from the image*, not as a pass and not as a failure
- a dpkg database with no installed packages → `NOT MEANINGFUL … a zero here is not a pass`, exit 1.
  An empty database satisfies every dependency there is, so the tool refuses to call that a result.

Version comparisons are delegated to `dpkg --compare-versions` in one batched call rather than
reimplemented, so the ordering is Debian's own; a reimplementation would have been a second answer to
the same question. On the 833-package migration system the corrected checker reports **3416 relations
checked, 0 unsatisfied, 31 settleable only by apt**.

`scripts/iso/collect-artifacts.sh` runs the ISO checks, extracts the database, calls the manifest tool
and gathers the files, so that every artifact has a command behind it rather than a recollection. It
was run against the synthetic image (7 artifacts, exit 0) and against an image with no squashfs, from
which the expected behaviour is to stop: it does, with `the image holds no /live/*.squashfs`.

`check-iso.sh` had the last remaining `printf | grep -q` in it replaced with a grep over a file. Under
`pipefail` that pipeline is a race — `grep -q` exits at the first match, `printf` is killed by
SIGPIPE while still writing a 50 000-line listing, and a file that *is* in the image is then reported
as missing. `collect-artifacts.sh` reads the volume descriptor fields it needs from the same extracted
squashfs rather than by piping, for the same reason.

## The live-build rehearsal

`PHASE4-ISO-BUILD.md` carries the measurements; what belongs here is what the rehearsal was for
and what it cost. The question was narrow — can this host, with no loop devices and no
`isohybrid`, produce a hybrid image that boots at all — because the alternative is discovering
the answer at the end of a desktop build. It could: 881,852,416 bytes, El Torito plus isohybrid
MBR plus GPT, an EFI loader, `filesystem.squashfs`, 257 packages in its own database.

Running `check-iso.sh` against a real live-build image for the first time then produced two
false results in the script, which is the reason for doing a rehearsal at all:

- the boot-option checks read `isolinux.cfg`. Both live-build's generated one and Mori's own
  `iso/config/bootloaders/isolinux.cfg` are a four-line wrapper whose content is `include
  menu.cfg`; the append lines are in `live.cfg`. Four checks therefore failed on every image,
  including one that was configured correctly.
- the options were matched as substrings. `username=mori` was satisfied by the rehearsal's
  `username=morilive`, `hostname=mori` by `hostname=mori-test`, and `splash` both by
  `nosplash` on the failsafe entry and by `menu background splash.png` in `stdmenu.cfg`. Had the
  first problem not existed, these four checks would have been silently green on an image that
  does not set them.

The fix searches every `.cfg` under `/isolinux`, restricts the match to `append` lines (kernel
command lines, for grub: `linux`/`module` lines), and anchors each option to a word boundary.
Both halves were then shown to work: the rehearsal image still fails `username=mori`,
`hostname=mori` and `splash` — correctly, because it has none of them — and a fixture with
`append boot=live components quiet splash username=mori hostname=mori` passes all four.

The artifact tools were run end-to-end against the same image, which is the only way to know
they work before there is a real image to feed them: 8 artifacts, and on the image's own 257
packages the dependency checker reports **611 relations checked, 0 unsatisfied**. That relation
count was re-derived from the status file with a separate one-pass script and agrees exactly,
so the checker is not skipping work; and `built_by_mori` is 0 for this image, which is right,
because the rehearsal installed nothing from a Mori archive.

## Still open, corrected at the close of the cycle

The section written here on 2026-12-26 said "no Mori archive has been published, no ISO has been built,
and no VM has been booted with a Mori image", and deferred the icon-theme rename "until after the first
successful boot". Both statements were true when written and are both false now, so they are replaced
rather than left standing:

- **Two images were built and both were booted.** `iso-20261226140957` (1,667,891,200 bytes, SHA-256
  `ef6225890840a8b718f828245a37167b59e98fa7c75973afda8ba3740e0b584b`) and the delivered
  `iso-20261226180943/mori-os-validation.iso` — also 1,667,891,200 bytes, SHA-256
  `95b7d091c1bfc3bb56c393c302ccdaf6eafafe65b00636e72b65470c50320d8c`, volume `MORI_LIVE_20261226-18:12`.
  `PHASE4-VM-VALIDATION.md` §5 is no longer empty: it holds the live boots, the fourteen journeys, and the
  installation (§9) with three further boots of the installed disk (§9.6, §9.7).
- **The image was installed and the installed system boots on its own.** 978 packages installed, 0
  not-installed, 0 failed units, `cutefish-dm` active and enabled, kernel command line
  `root=/dev/vda2 LABEL="Mori" UUID=7d5fc60c-126c-4fe8-9ba0-4374d9a059e9`, and a boot from factory
  `OVMF_VARS.fd` that has never seen this installation (`BdsDxe: starting Boot0001 "UEFI Misc Device"`).
- **No archive was published, deliberately.** Publishing is out of scope for a validation image and the
  owner has not authorised a release; the local archive that fed the image exists on the build host only.
- **The icon-theme rename is still deferred**, and the reason changed: not "before the first boot", but
  because the delivered image still ships `/usr/share/icons/Cutefish` (verified in
  `mori-os-validation-file-list.txt`), so the rename is now a change to a validated artifact rather than
  to an unvalidated one. It belongs with the package-identity waves in
  `PHASE4-PACKAGING-INDEPENDENCE.md`, not with this cycle.
- Still open and now measured: Gate E is not passed (three findings, §5 of the quality report); the
  organisation-wide build is red on `mori-packaging`'s scheduled run of `main` and on `mori-clock`
  (owner items O-1, O-2); 38 pull requests remain open, of which 22 sit on a chained base branch.
