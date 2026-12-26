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

## Still open at the time of writing

- The migration test has been written but **not yet run**; it needs both archives, which is why
  pass 2 exists.
- No Mori archive has been published, no ISO has been built, and no VM has been booted with a
  Mori image. `PHASE4-VM-VALIDATION.md` stays empty of results until that happens.
- The icon-theme directory rename (`/usr/share/icons/Cutefish` → `Mori`, five repositories) is
  deliberately deferred until after the first successful boot, so that a boot failure has one
  fewer cause to search through.
