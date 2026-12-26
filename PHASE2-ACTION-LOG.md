# Mori OS — Phase 2 Action Log (Laptop Development Environment)

Machine: `Macbook` · user `aasif` · date 2026-12-25 · workspace `~/Projects/Mori-OS/`

Scope discipline for this phase: **read-only inspection, workspace creation, and local
documentation only.** No package was installed, no APT source was touched, no file under `/etc`,
`/usr` or `/var` was written, and nothing was pushed to GitHub. The two actions that need approval
(`apt update` and the dependency install) are recorded as *proposed*, not done.

---

## 1. System inspection (read-only)

| Item | Result | How verified |
|---|---|---|
| Distribution | `Cutefish 1.0`, `VERSION_CODENAME=trixie`, `ID=cutefish`, `ID_LIKE=debian` | `cat /etc/os-release` |
| Base | Debian 13 (trixie), `Debian:13.8/stable` in apt metadata | `apt-cache policy` |
| Kernel | `6.12.122+deb13-amd64` (Debian 6.12.122-1, built 2026-12-15) | `uname -a` |
| Architecture | `amd64` / x86_64 | `dpkg --print-architecture` |
| Session | Wayland, `XDG_CURRENT_DESKTOP=Cutefish`, `WAYLAND_DISPLAY=cutefish-0` | environment, `loginctl` |
| Display manager | `cutefish-dm.service` active | `systemctl list-units` |
| Running components | compositor, dm, dm-helper, session, core services, apprun, mountd, polkit agent, filemanager, settings, calendar, clock, text-editor | `ps -eo comm` |
| Disk | 234 GB total, 6.4 GB used, **215 GB free** on `/` (single partition, no separate `/home`) | `df -h` |
| Disk encryption | **none** — `sda2` is plain `ext4`, no LUKS, no device-mapper target. Recorded because it constrains where a secret may be stored (§10) | `lsblk -o NAME,FSTYPE,MOUNTPOINT`, `dmsetup ls` |
| Memory | 7.7 GiB total, 4.6 GiB available, 3.8 GiB swap | `free -h` |
| CPU | 4 threads, Intel i5-6200U @ 2.30GHz | `/proc/cpuinfo`, `nproc` |
| Installed Cutefish packages | 24 `cutefish-*` / `xdg-desktop-portal-cutefish` packages, all `1.0~git2026…+ci2026122…` | `dpkg -l` |
| Install type | **Package install**, not source: components come from CI-built `.deb` files | `dpkg -l`, APT sources below |
| APT main sources | `deb.debian.org` trixie `main contrib non-free-firmware` + `trixie-security` + `trixie-updates`, with `deb-src` enabled | `/etc/apt/sources.list` |
| APT Cutefish sources | `download.cutefish.org/debian trixie-nightly` (`cutefish.list`) and `download.cutefish.org/reef trixie-nightly` (`cutefish-reef.sources`, signed by `/usr/share/keyrings/cutefish-reef.asc`) | `/etc/apt/sources.list.d/` |
| APT pinning | none (`/etc/apt/preferences.d` empty) | inspected |
| Pre-existing source trees | none: no `.git` anywhere under `$HOME`, no `/usr/src` content | `find`, `ls` |
| APT index freshness | **stale** — last full update 2026-12-08; `pkgcache.bin` rebuilt 2026-12-25 10:28 | `/var/lib/apt/lists` |

### Toolchain state (before this phase)

Present: `git 2.47.3`, `python3 3.13.5`, `curl 8.14.1`, `perl 5.40.1`, `gtk-update-icon-cache 4.18.6`.

Absent: **every compiler and every build tool.** No `gcc`, `g++`, `make`, `cmake`, `ninja`,
`pkg-config`, `clang`, `dpkg-buildpackage`, `dpkg-parsechangelog`, `devscripts`, `equivs`, `gh`,
`qemu`, `live-build`, `zig`, `rustc`. Qt5 and Qt6 **runtime** libraries are installed
(5.15.15 and 6.8.2) but no `qt6-*-dev` packages. This is a desktop image, not a development image.

### Authentication state (no secrets read or written)

`git config --global` is empty (no identity, no credential helper). No `gh` CLI, no `~/.config/gh`,
no `~/.git-credentials`, no `~/.netrc`, no `~/.ssh`. **No GitHub authentication is configured on
this machine, and none was needed**: all 27 repositories under `Morii-OS` are public, so the whole
workspace was cloned anonymously over HTTPS.

---

## 2. Workspace created

| Action | Detail | Rollback |
|---|---|---|
| Created `~/Projects/Mori-OS/` | New directory; nothing pre-existing was moved into it | `rm -rf ~/Projects/Mori-OS` |
| Cloned 27 Mori repositories | `git clone https://github.com/Morii-OS/<repo>.git` (see §3) | same |
| Added `upstream` remote to 25 repos | `git remote add upstream https://github.com/cutefishos/<upstream>.git`, then `git fetch --tags upstream` | `git remote remove upstream` |
| Set blocking push URL on every `upstream` | `git config remote.upstream.pushurl BLOCKED-no-push-to-upstream.invalid` on all 25 upstream-bearing repos (see §9) | `git config --unset remote.upstream.pushurl` |

Two clones from the first attempt were left incomplete by a network drop and were deleted and
re-cloned; nothing else was removed. `mori-documentation` and `mori-screenshot` have no `upstream`
remote because no upstream code exists for them — verified as README-only commits `3f1d43e` and
`7a30a94`, matching `MIGRATION_STATUS.md`.

## 3. Remote verification

For every checkout: `origin` URL equals `https://github.com/Morii-OS/<repo>.git`, `upstream` URL
equals `https://github.com/cutefishos/<mapped-name>.git`, and `origin/main` == `upstream/main`.

The local commit counts reproduce the Phase 1 table exactly, which independently confirms that this
machine holds the same history that was migrated — not a later upstream drift:

`mori-compositor 649 @0419151` · `mori-toolkit 366 @ffbc7e7` · `mori-framework @9c61873` ·
`mori-core 612 @edf144f` · `mori-files 710(main) @1e7ae30` · `mori-settings 844 @2b1163e` ·
`mori-terminal 346 @3189cbd` · `mori-packaging 132 @95dba08` · `mori-os 26 @3dc3f24` ·
`mori-icon-theme 7 tags @e8cd78d`.

### The two repositories with no upstream counterpart

Both were inspected rather than assumed. Neither contains invented code, and each README states that
this is deliberate:

| Repository | Contents | README position |
|---|---|---|
| `mori-screenshot` | `README.md` only | "Status: intentionally empty. No code has been migrated." Upstream has no standalone screenshot app — capture lives inside the compositor, which `mori-compositor` carries |
| `mori-documentation` | `README.md` only | "Status: intentionally empty. No content has been migrated." Upstream docs live inside `cutefishos/cutefish` (→ `mori-os`) and the website repo, so there is no clean source tree to copy |

The consequence for this workspace: 25 of the 27 checkouts can receive upstream fixes, and the two
placeholders can only gain content that Mori writes itself. `mori-os/docs/LOCAL_DEVELOPMENT.md`
therefore records the local development guide in `mori-os`, where the documentation already is,
instead of inventing a `mori-documentation` structure.

---

## 4. Phase 1 review (read-only, nothing merged)

All seven pull requests are `open`, `merged: false`, all dated 2026-12-24, base `main`:

| PR | Branch | Scope |
|---|---|---|
| mori-os#1 | `mori/foundation` | 5 commits, +1311/−20, nine documentation files |
| mori-packaging#1 | `mori/system-identity` | `os-release`: `ID=cutefish` → `ID=mori`, keeps `ID_LIKE=debian`, `VERSION_CODENAME=trixie` |
| mori-files#1 | `mori/os-release-compat` | `isDesktopIdLine()` accepts `cutefish` **and** `mori` |
| mori-settings#1 | `mori/branding` | `isCutefishSystem()` accepts both ids; visible strings |
| mori-core#1 | `mori/session-branding` | session entry `Name`/`Comment` only — `DesktopNames=Cutefish;` deliberately unchanged |
| mori-installer#1 | `mori/branding` | 14 user-visible strings |
| mori-compositor#1 | `mori/branding` | notification `GetServerInformation`, `_NET_WM_NAME`, inhibitor `who` |

### The `ID=mori` compatibility claim, checked against source

I searched all 27 checkouts for consumers of `os-release`, not just the two the PRs name. The result
is that the PR set is **complete for `ID`**:

- `mori-files/src/core/config.cpp:36` — the only other hard `ID=cutefish` string comparison in the
  tree, patched by mori-files#1.
- `mori-settings/src/pages/about/aboutinfo.cpp:65` — `osRelease("ID") == "cutefish"`, patched by
  mori-settings#1.
- `mori-installer/daemon/plan.cpp:298` — reads **only** `VERSION_CODENAME`, never `ID`. This is why
  mori-packaging#1 keeping `VERSION_CODENAME=trixie` is load-bearing: the installer's Debian
  target-detection breaks if it changes. `mori-installer/tests/plan_test.cpp:154` asserts this.
- No other repository compares `ID`. `mori-core/session/application.cpp` sets
  `QT_QPA_PLATFORMTHEME=cutefish` and `XDG_CURRENT_DESKTOP=Cutefish`; those are desktop identifiers,
  not os-release, and mori-core#1 correctly leaves them alone.

### Ordering constraint that matters later

**mori-packaging#1 must not reach a running system before mori-files#1 and mori-settings#1 are
installed**, or `/Applications` visibility, app-bundle handling and the About page silently regress.
The three PRs are a set, not independent changes.

### PR branches verified from the local clones

`git fetch origin` carried the pull-request heads, so each was compared against the SHA the GitHub
API reports. All seven match exactly, which also proves the clones hold complete refs rather than a
shallow default branch:

| Repository | Branch | Local HEAD | GitHub PR head | Match |
|---|---|---|---|---|
| mori-os | `mori/foundation` | `8480f7e5` | `8480f7e5` | ✓ |
| mori-packaging | `mori/system-identity` | `e7991333` | `e7991333` | ✓ |
| mori-files | `mori/os-release-compat` | `6dd3356b` | `6dd3356b` | ✓ |
| mori-settings | `mori/branding` | `514bc350` | `514bc350` | ✓ |
| mori-core | `mori/session-branding` | `2ab121c8` | `2ab121c8` | ✓ |
| mori-installer | `mori/branding` | `f26b625f` | `f26b625f` | ✓ |
| mori-compositor | `mori/branding` | `91c068ec` | `91c068ec` | ✓ |

No checkout was moved off `main` and no local commit exists on any `main`; the only local branch is
`mori/dev-environment` in `mori-os`, created for the staged documentation below.

---

## 5. Dependency report

Sources: `mori-os/docs/building.md` (steps 1, 4) and the authoritative `Build-Depends` fields in
`mori-packaging/debian/<project>/debian/control`. Installed state checked with
`dpkg -s <pkg> | grep '^Status: install ok installed'`; availability with `apt-cache policy`.

**Headline: the union is 97 distinct packages, and 96 of them are available from the configured Debian
trixie archive.** The one exception is the Zig compiler: `apt-cache policy zig` returns nothing and
there is no `zig` package in trixie, so `mori-terminal`'s libghostty-vt build must download Zig
0.17.1 from ziglang.org and verify it by minisign, exactly as `docs/building.md` step 3 already
prescribes. Nothing else needs another source. Two are special in kind rather than in origin:
`cutefish-toolkit`/`cutefish-framework` are Build-Depends of the components, i.e. built locally, not
installed from APT; and `cutefish-ghostty-vt-dev` is built from pinned tarballs with that Zig.

### Already installed (8 of 97)
`git`, `python3`, `curl`, `perl`, `gtk-update-icon-cache`, `dbus-daemon`, `bubblewrap`, `libmpv2`.
The other 89 are missing.

### Missing and required for the packaging workflow itself
`devscripts` (provides `dcmd`, used by `build.sh`'s `install_built`) and `equivs` (provides
`mk-build-deps`). Both are absent, so `build.sh --install` currently fails its own precondition at
line 151 with `Error: --install needs devscripts and equivs` rather than touching the system.
`lintian` and `dh-make` are also absent; neither is required by the build.

### Missing and required by the core desktop (build-essential tier)
`build-essential` (pulls gcc/g++/make/dpkg), `cmake`, `ninja-build`, `pkg-config`, `clang`,
`debhelper`, `dpkg-dev`, `fakeroot`, `gettext`, `minisign`, `generate-ninja`.

### Missing and required by the components
`libwayland-dev`, `libwayland-bin`, `wayland-protocols`, `libegl-dev`, `libgles-dev`, `libgbm-dev`,
`libdrm-dev`, `libxkbcommon-dev`, `libinput-dev`, `libseat-dev`, `libudev-dev`, `libsystemd-dev`,
`libpam0g-dev`, `libfontconfig-dev`, `libfreetype-dev`, `libharfbuzz-dev`, `libicu-dev`,
`libexpat1-dev`, `libpng-dev`, `libjpeg-dev`, `zlib1g-dev`, `libwebp-dev`, `libtiff-dev`,
`libheif-dev`, `libjxl-dev`, `liblcms2-dev`, `libopenjp2-7-dev`, `libhwy-dev`, `libabsl-dev`,
`libpipewire-0.3-dev`, `libspa-0.2-dev`, `libavcodec-dev`, `libavformat-dev`, `libavutil-dev`,
`libswscale-dev`, `libva-dev`, `libxcb1-dev`, `libxcb-composite0-dev`, `libxcb-xfixes0-dev`,
`libxcb-shape0-dev`, `libxcb-sync-dev`, `libarchive-dev`, `libfuse3-dev`, `libmtp-dev`,
`libsmbclient-dev`, `libssh-dev`, `libzip-dev`, `libcrypt-dev`, `libxcursor-dev`, `libpcre2-dev`,
`libbz2-dev`, `liblzfse-dev`, `liblzma-dev`, `libcurl4-openssl-dev`, `libical-dev`,
`qt6-base-dev`, `qt6-base-private-dev`, `qt6-declarative-dev`, `qt6-declarative-private-dev`,
`librsvg2-dev`, `libgtest-dev`.

### Missing and specific to `mori-webkit` (not covered by `docs/building.md` at all)
`gperf`, `libavif-dev`, `libepoxy-dev`, `libglib2.0-dev`, `libgstreamer1.0-dev`,
`libgstreamer-plugins-base1.0-dev`, `libpsl-dev`, `libseccomp-dev`, `libsqlite3-dev`, `libssl-dev`,
`libwoff-dev`, `libxml2-dev`, `libxslt1-dev`, `unifdef`, `ruby`, `xdg-dbus-proxy`.

### Missing and specific to `mori-computer-use`
`rustc`, `cargo`, and 14 `librust-*-dev` crates. Note `.cargo/config.toml` builds offline against
Debian's packaged crates, so the packaged `-dev` crate set is required, not just `rustc`/`cargo`.

### Incompatible / risky

1. **`libmpv-dev` is the one package that removes something.** It depends on `libjack-dev` →
   `libjack0`, and `libjack-jackd2-0` (installed) `Conflicts: libjack0`. So installing it removes
   `libjack-jackd2-0`. Impact assessed as *low but real*: `libmpv2` needs
   `libjack-jackd2-0 | libjack-0.125`, and `libjack0` **provides** `libjack-0.125`, so
   `cutefish-video-player` and `libavdevice61` keep a satisfied dependency and audio is unaffected
   (PipeWire does not route through jackd2 here). It is still a removal from the working desktop, so
   it is offered separately rather than bundled into the core install.
2. **No obsolete dependencies found.** Every `Build-Depends` name resolves in trixie.
   `docs/building.md` claims `libpcre2-16` was dropped and `libghostty-vt` fetched — the control
   files confirm `terminal` needs only `libpcre2-dev` and `cutefish-ghostty-vt-dev`.
3. **`docs/building.md` is incomplete for packaging builds.** It lists what a *source* build of the
   desktop needs and omits the whole `mori-webkit` dependency set, which `mori-packaging` builds.

---

## 6. Build workflow validation

`mori-packaging/debian/build.sh` (334 lines) was read in full, not sampled.

- Line 30: `SOURCES="$(dirname "$PACKAGING")"` — checkouts must be siblings of `mori-packaging`. Our
  layout satisfies this.
- Line 71: arguments are validated against `versions`, so `build.sh mori-toolkit` fails with
  `Error: mori-toolkit is not in versions`. **Confirmed by reading the code, as Phase 1 reported.**
- Line 204: `src="$SOURCES/$project"` — the checkout is resolved by the **upstream** name. This is
  the whole mismatch, and it is the only place it bites.
- Line 217: the guard `git -C "$src" rev-parse --verify --quiet HEAD` is what a symlink has to
  satisfy. `git -C` follows a symlinked directory, and line 295
  (`git -C "$src" archive`) and line 313 (`tar -C "$src"`) both follow it too. **The symlink bridge is
  sound.**
- Line 225: refuses to build when `versions` and the changelog disagree, so a Mori-side re-targeting
  of `versions` must move the changelogs with it.
- Lines 324–327 / 13 (`build.sh` builds committed `HEAD`): uncommitted edits are silently ignored.
  Commit before building.
- `vendor` files exist for `cutefish-toolkit` (Skia) and `cutefish-framework` (PDFium); line 309
  errors "fetch it first" when the fetched tree is absent.

### `versions` inventory: 26 entries, exactly as documented

23 need a checkout (bridgeable by symlink), 2 are checkout-less (`cutefish-desktop` native
`3.0 (native)`; `cutefish-ghostty-vt` has an `upstream` tarball pin), and **`plymouth-theme` is the
one entry with no Mori repository at all** — a full-set build needs `--skip plymouth-theme` until
that repository decision is made. 23 + 2 + 1 = 26. ✓

### Executed on this machine, not inferred

These three paths in `build.sh` are side-effect-free, so they were run rather than only read (§4
validation confirmed `mori-packaging/out/` was never created):

```
$ mori-packaging/debian/build.sh mori-toolkit
Error: mori-toolkit is not in versions          # arg validation, line 71

$ mori-packaging/debian/build.sh --list cutefish-toolkit
cutefish-toolkit                                 # accepted, exits at line 143

$ mori-packaging/debian/build.sh --list
cutefish-toolkit cutefish-framework qt-plugins icons wallpapers plymouth-theme
cutefish-core cutefish-compositor cutefish-dm filemanager cutefish-ghostty-vt
terminal xdg-desktop-portal-cutefish settings system-monitor disk-utility clock
text-editor video-player calendar calculator preview cutefish-computer-use
cutefish-installer cutefish-webkit cutefish-desktop
```

Two things that listing proves and reading alone did not: the dependency graph resolves for all 26
entries with **no cycle**, and **`plymouth-theme` sits 6th in the order**, so an unbridged full build
fails early rather than late — a whole-set run needs `--skip plymouth-theme` from the start.

### Name bridge

Validated mechanically rather than by eye. Parsing `mori-packaging/versions` gives **26 entries**;
classifying each by its packaging says **24 need a source checkout** (25 minus `cutefish-desktop`,
which is `3.0 (native)`, and `cutefish-ghostty-vt`, which has an `upstream` tarball pin — note
`plymouth-theme` is `3.0 (quilt)` and therefore *does* need one). The bridge supplies 23 of those 24.

| Check | Result |
|---|---|
| Bridge pairs whose Mori checkout exists on disk | 23 / 23 |
| Bridge pairs whose upstream name is a `versions` key | 23 / 23 |
| Bridge pairs with a real `debian/<name>/debian/source/format` | 23 / 23, all `3.0 (quilt)` |
| Projects needing a checkout but not bridgeable | **1 — `plymouth-theme`** |
| Bridge entries that point at nothing needing them | 0 |

So `DEVELOPMENT_SETUP.md`'s "23 entries above" figure is confirmed correct, and the 24th is the known
missing repository. A full-set `build.sh` run therefore needs `--skip plymouth-theme`, which is the
only way that gap can appear.

Implemented as `mori-os/scripts/name-bridge.sh` with `--check`, `--create`, `--remove`. It only ever
creates a symlink where nothing exists, reports a conflict rather than overwriting, and removes only
links that point at exactly the expected Mori directory. Reversible: `rm` of 23 symlinks, or
`name-bridge.sh --remove`. **Not yet applied** — it is a workspace change held for your go-ahead so
that Phase 2 ends with a clean tree.

### CI findings

`mori-packaging/.github/workflows/build.yml` hardcodes the upstream org at lines 62, 182 and 303
(`https://github.com/cutefishos/$project.git`) and checks each project out into a directory named
after the **upstream** project. So Mori CI needs both a URL change and the same name mapping the
symlink bridge encodes — matching the ROADMAP's "requires a component-name to repository-name map in
the workflow".

`iso/build.sh` requires root and runs `lb clean --purge`; it is untouched this phase.

---

## 7. Documentation accuracy against this machine

`mori-os` has no top-level `DEVELOPMENT_SETUP.md`, `ARCHITECTURE.md`, `REPOSITORY_MAP.md`,
`MIGRATION_STATUS.md` or `ROADMAP.md` on `main`. All five exist only on the unmerged
`mori/foundation` branch (mori-os#1). Reading them therefore requires the branch, which is a trap for
a fresh clone.

Outdated or unsafe for this laptop, found in `DEVELOPMENT_SETUP.md` Part C:

1. **Wrong workspace path.** It prescribes `mkdir -p ~/mori` and `git clone …/mori-os.git .` so that
   `mori-os` *is* the workspace root. The agreed location is `~/Projects/Mori-OS/` with `mori-os` as
   a sibling. Had the doc's commands been run here, `build.sh` would still work (it only needs
   siblings) but the log's `rm -rf ~/mori` rollback would be wrong. Our layout is documented in
   `docs/LOCAL_DEVELOPMENT.md` instead.
2. **`sudo apt install` of ~400 packages with no pre-check** (C3). On this machine one of them
   removes a package; the doc does not mention it.
3. **`build.sh --install` is offered without warning** that it `apt-get install --reinstall`s over
   the packaged desktop and that `mk-build-deps -r` may *remove* conflicting packages to satisfy
   build dependencies. On a package-installed Cutefish this is the fastest way to break the running
   session. Flagged in the guide; do not use it here until a Mori APT repository exists.
4. **`-DCMAKE_INSTALL_PREFIX=/usr` + `sudo cmake --install`** is presented as the normal loop. It
   overwrites files owned by the installed `cutefish-*` deb packages, leaving dpkg's database
   lying about the system. Not destructive of the desktop, but it defeats clean package upgrades.
5. The claim that a *source* install may exist (C1, "If it reports nothing, you have a source
   install") — on this machine the answer is unambiguous: package install, 24 `cutefish-*` packages.
6. `docs/building.md` step 5 would have you `systemctl disable sddm && enable cutefish-dm`. Here
   `cutefish-dm` is already the active display manager and there is no sddm, so that step is a
   no-op at best and a login-breaking mistake if run with the names transposed.

---

## 8. Approved plan and what was executed

Approved after this report was presented: install the **core + component development library** tier,
leave the symlink bridge unapplied, stage the new documentation without committing it, and let the
owner run `gh auth login` personally for future pushes.

Two corrections to the figures I quoted when asking, recorded so the approval is not remembered
wrongly:

1. **`devscripts` + `equivs` were dropped from the transaction.** They are needed only by
   `build.sh --install`, which this report advises against on a package-installed desktop, and
   simulating them showed they alone pull **300 extra packages** of Perl and documentation tooling.
   Including them would have tripled the footprint for a path we do not intend to use. Install them
   later if `--install` is ever chosen: `sudo apt install -y devscripts equivs`.
2. **Recommends were not installed.** apt parsed the flag as disabling them, so the transaction was
   **356 packages / 211 MB** rather than the 393 / 285 MB simulated with recommends. This is the
   leaner of the two and still satisfies every `Depends:` in the control files. If a later build
   fails on a missing tool that was only a *Recommends* (candidates: `libtool`, `po4a`, `manpages-dev`),
   add that one package rather than reinstating the whole recommends set.

| Step | Command | Result |
|---|---|---|
| Index refresh | `sudo apt-get update` | 5 sources hit, 0 failures. Changed no installed package. |
| Pre-flight | `apt list --upgradable` | **0 upgradable** — the system was already current. |
| Pre-flight | `apt-get -s install <88 pkgs>` | `0 upgraded, 356 newly installed, 0 to remove, 0 not upgraded` |
| Install | `sudo apt-get install -y <88 pkgs>` | **356 configured, 0 removed, 0 errors** — see §9 |
| Stage docs | `git switch -c mori/dev-environment && git add …` | 4 files, **+282 lines**, **staged not committed** on `mori/dev-environment`; HEAD still `3dc3f24` == `upstream/main` |

### Documentation deviation

`mori-os/.gitignore` line 1 is `/*` with a whitelist, because upstream uses that repository *as* the
workspace directory and must not see the component checkouts in its status. Our layout makes
`mori-os` a sibling instead, so `scripts/` was ignored and the bridge tool could not be tracked. One
`!/scripts/` line with the reason was added to `.gitignore`. Reversible: drop the line.

## 9. Post-clone and post-install verification

Checks that are independent of the running install, executed after the clones settled. Two of the 26
directories present at that moment were still being written by the earlier retries, so every check
below is a re-run against final state rather than a restatement of §3.

| Check | Command | Result |
|---|---|---|
| Origin URLs | loop over `git remote get-url origin` | **27/27** exactly `https://github.com/Morii-OS/<dir>.git`, no exceptions |
| Upstream URLs | loop over `git remote get-url upstream` | **25/25** present and matching the mapping documented in `REPOSITORY_MAP.md`, including all nine renames; `mori-screenshot` and `mori-documentation` correctly have none |
| Remote sanity | `bash /tmp/mori-phase2/verify-remotes.sh` | `repos_checked=27 problems=0` |
| Push guard coverage | `git config --get remote.upstream.pushurl` per repo | **25/25** — the 22 from §2 plus `mori-icon-theme`, `mori-wallpapers`, `mori-webkit`, all normalised to the identical string |
| Guard is effective | `git push upstream HEAD:refs/heads/guard-test` in `mori-toolkit` | `fatal: 'BLOCKED-no-push-to-upstream.invalid' does not appear to be a git repository` — refused before any credential or network write |
| No origin override | `git config --get remote.origin.pushurl` per repo | unset everywhere, so `origin` still pushes to Mori and nothing redirects a legitimate push |
| Bridge still inert | `mori-os/scripts/name-bridge.sh --check` | **23 `missing`, 0 created** — every mapping now has a checkout and none has been applied, as approved |
| Desktop untouched | `pgrep -af cutefish`, `loginctl list-sessions`, `dpkg -l \| grep -c cutefish`, `apt list --upgradable` | dm, dm-helper, session, compositor, appruntime, services running; sessions 3 (user, tty2) and 4 (manager); **24 Cutefish packages; 0 upgradable** |

### Install result

The approved transaction completed with no removals and no package errors.

| Measure | Value |
|---|---|
| apt summary | `0 upgraded, 356 newly installed, 0 to remove and 0 not upgraded` — 211 MB of archives, 967 MB added |
| `Setting up` lines | **356** — every planned package configured |
| `Removing` / `Purging` lines | **0** |
| `dpkg: error` / `dpkg: warning` lines | **0** |
| Disk | 6.5 GB → 7.7 GB used, 214 GB free |
| Toolchain now present | `cc` GCC 14.2.0, `clang` 19.1.7, `cmake` 3.31.6, `ninja` 1.12.1, `qmake6`, `dpkg-buildpackage`, `dpkg-parsechangelog`, `pkg-config`, `git` |
| Audio stack | `libjack-jackd2-0` **still installed** — `libmpv-dev` was excluded exactly to avoid the `libjack0` conflict, and nothing had to be replaced |
| Cutefish packages | **24 before, 24 after** — unchanged |
| Upgradable | **0** — the install pulled no newer version of anything already present |
| Desktop processes | `cutefish-dm`, `cutefish-dm-helper`, `cutefish-session`, `cutefish-compositor`, `cutefish-appruntime`, `cutefish-services` all still running; sessions 3 (user, tty2) and 4 (manager) intact |

| Requested-package audit | loop `dpkg -s` over the 88 names in `/tmp/mori-phase2/final-list.txt` | **88/88 `install ok installed`** — nothing in the request was silently dropped. `libcurl` resolves to `libcurl4-openssl-dev` 8.14.1 |
| Only warning in the log | `grep -E 'E: |dpkg: error' install.log` | none. `dpkg-preconfigure: unable to re-open stdin` is expected when apt runs non-interactively and changes nothing |

### Final clone: `mori-webkit`

The clone deliberately stopped while apt held the link and completed afterwards. `HEAD` =
`origin/main` = `upstream/main` = `81dfa555`, 34,722 tracked files, clean working tree, `upstream`
added as `cutefishos/cutefish-webkit` and guarded, and zero tags — matching GitHub exactly, which
`git ls-remote --tags upstream` confirms rather than a dropped fetch. The workspace is now **27/27**.

### Main-line parity, checked repo by repo

`git rev-parse origin/main` against `upstream/main` in all 27 checkouts: **25/25 identical**, plus the
two README-only placeholders. No Mori-side commit has landed on `main` anywhere, so the seven open
pull requests are still the only divergence from upstream, and every repository can still
`merge --ff-only` from upstream.

Notable SHAs, recorded so a later phase can detect drift: compositor `0419151`, toolkit `ffbc7e7`,
framework `9c61873`, core `edf144f`, files `1e7ae30`, settings `2b1163e`, packaging `95dba08`,
os `3dc3f24`, icon-theme `e8cd78d4`, webkit `81dfa555`, display-manager `4e6adca`, installer `1d27859`.

### Build-dependency audit, executed against the real control files

`dpkg-checkbuilddeps` against all 26 `mori-packaging/debian/<project>/debian/control` files — the
authoritative declaration, not `docs/building.md`, and not my earlier name matching:

| Result | Projects |
|---|---|
| **All build dependencies satisfied (23)** | calculator, calendar, clock, cutefish-compositor, cutefish-core, cutefish-desktop, cutefish-dm, cutefish-framework, cutefish-ghostty-vt, cutefish-installer, cutefish-toolkit, **cutefish-webkit**, disk-utility, filemanager, icons, plymouth-theme, preview, qt-plugins, settings, system-monitor, text-editor, wallpapers, xdg-desktop-portal-cutefish |
| Rust tier excluded (1) | cutefish-computer-use — `cargo`, `rustc` and ~20 `librust-*-dev` crates |
| Deliberately excluded (1) | video-player — `libmpv-dev (>= 0.35)`, kept out to protect `libjack-jackd2-0` |
| Not obtainable from APT (1) | terminal — `cutefish-ghostty-vt-dev`, a package this packaging set produces |

Two findings that only the executed check produced:

1. **`mori-webkit` needs nothing further.** §5 flagged its dependency set as missing from
   `docs/building.md`; the approved 88-name list happened to cover it anyway (`unifdef`, `ruby`,
   `libjxl-dev`, `libwoff-dev`, `libgstreamer-plugins-base1.0-dev`, `xdg-dbus-proxy` are all
   `install ok installed`). The documentation gap stands, the dependency gap does not.
2. **`terminal` has a bootstrap dependency, not a missing package.** `cutefish-ghostty-vt-dev` is
   produced by `cutefish-ghostty-vt` in this same packaging set, so `mori-terminal` cannot build until
   that package is built and installed once. That is an ordering fact for the next phase, and it is
   invisible in `docs/building.md`.

### Details worth knowing

- `moc` is not on `PATH`. This is not a missing dependency: Debian's Qt6 puts the tools under
  `/usr/lib/qt6/libexec/`, and `find_package(Qt6)` locates them there. Verified present.
- Qt6 runtime is `6.8.2+dfsg-9+deb13u2`; `dpkg -l` shows **1284 packages, all `ii`** — no
  half-installed or broken package anywhere after the transaction.
- `mori-webkit` upstream `cutefishos/cutefish-webkit` genuinely has **zero tags** on GitHub, confirmed
  with `git ls-remote --tags`, so the local count of 0 is correct rather than a failed fetch.
### Still missing after the approved tier

Corrected against the `dpkg-checkbuilddeps` audit above, which supersedes the projections in §5.

| Item | Why absent | Effect |
|---|---|---|
| Zig 0.17.1 | Not in Debian trixie at any version | `libghostty-vt` cannot be rebuilt from source; the packaged 1.0.1 runtime stays in use. Nothing else in the set needs Zig |
| `libmpv-dev` | Excluded from the approved tier to protect `libjack-jackd2-0` | `mori-video-player` is the only project blocked by it |
| Rust toolchain + `librust-*-dev` crates | A separate tier, never approved | only `mori-computer-use` |
| `cutefish-ghostty-vt-dev` | Not an APT package at all — built by this packaging set | blocks `mori-terminal` until built once (see finding 2 above) |
| `devscripts`, `equivs` | Dropped before execution (300 extra packages) | `build.sh --install` unusable; plain `build.sh` is unaffected |
| ~~`libgtk-3-dev`, `libqt6webengine6-data`~~ | **§5 was wrong to list these as needed.** `debian/cutefish-webkit/debian/control` depends on neither; webkit's real requirements are all installed | none — no action wanted |

## 10. Credentials and authentication

**Nothing in this workspace authenticates to GitHub.** All 27 repositories are public, so every clone
and every fetch in this phase was anonymous HTTPS. No token, password, key, `~/.netrc`,
`~/.git-credentials` or credential helper was created, read, or written on this machine, and no
credential appears in any file, commit, or workflow here.

Findings, stated plainly because they matter more than the setup:

- A GitHub classic personal access token and this machine's sudo password were transmitted in the
  Phase 2 task text. Both must be treated as **compromised**. On GitHub: revoke the token at
  *Settings → Developer settings → Personal access tokens → (the `ghp_…` token) → Delete*. For the
  login password: `passwd`.
- The Phase 1 documentation already flagged the same problem for the migration token
  (`DEVELOPMENT_SETUP.md`, "Security notes": *"It should be revoked or rotated now, since it was
  transmitted in plaintext."*). If that token is the one being reused, revoking it covers both.
- A replacement, if one is ever created, should be a **fine-grained** token scoped to the `Morii-OS`
  organization only, with Contents read/write, no administration rights and a short expiry — never a
  classic token with repo-wide scope. See the auth decision below for why nothing was created here.

### The disk is not encrypted — this decided the auth model

Raised when the owner asked how to grant GitHub access, and the reason the answer is "don't":
`lsblk` shows `sda2` as plain `ext4` mounted at `/`, with **no LUKS and no device-mapper target**
(`dmsetup ls`: no targets). Any token written to disk is therefore plaintext. Supporting facts checked
on the way: `gh` 2.46.0 is available from the existing Debian trixie main source; there is no
`~/.ssh`; an ssh agent is already running at `/run/user/1000/openssh_agent` with no identities; and
this git build ships only `git-credential-cache` and `git-credential-store` — no `libsecret` helper,
so git cannot park a credential in the running gnome-keyring without another install.

**Decision, taken by the owner:** no credential goes on this laptop. The agent clones, fetches,
branches, builds and commits; **the owner runs every `git push`** from a terminal here. `gh` was
deliberately not installed. This also makes Phase 3's earlier advice in this section obsolete, so it
is corrected rather than repeated:

```shell
git log --oneline origin/main..HEAD   # owner reviews what would go
git push -u origin <branch>           # owner runs this; the agent does not
```

Stated precisely, because "no credential on the laptop" is not quite achievable over HTTPS: when the
owner pushes, *something* on this machine must still authenticate. What the decision removes is a
credential that this agent can use or that survives in a file. With no helper configured, git prompts
for a username and token on every push and keeps nothing — which is the intent. If prompting every
time becomes annoying, the disk-safe option is memory-only caching, never `credential-store`:

```shell
git config --global credential.helper 'cache --timeout=3600'   # RAM only, expires
git config --global --unset credential.helper                  # undo
```

`credential.store` must not be used on this machine: it writes `~/.git-credentials` in plaintext, and
the disk is unencrypted. `gh auth login` has the same weakness with `hosts.yml`.

If an agent-side push is wanted later, the recommended route is a passphrase-protected **ed25519**
key added to the running agent — its private key is encrypted at rest, so the absent disk encryption
stops mattering — registered as a per-repository deploy key rather than account-wide, with
`git config --global url."git@github.com:".insteadOf "https://github.com/"` so the documented HTTPS
remotes keep working. Undo with one `--unset`. A fine-grained token remains the fallback only, since
`gh` stores it unencrypted in `~/.config/gh/hosts.yml`.

Until this stays true, `git push` from this workspace fails on authentication, which is the correct
behaviour for a phase that authorises no pushing. As a second belt, every `upstream` remote has
`remote.upstream.pushurl` set to an unresolvable host, so a misdirected push to `cutefishos` cannot
succeed even with working credentials. Undo with `git config --unset remote.upstream.pushurl`.

Re-verified after the install completed, because `apt` runs as root and could in principle have
touched system credential configuration: `~/.git-credentials`, `~/.netrc` and
`~/.config/gh/hosts.yml` are all still absent, `git config --global` holds no `credential.*` entry,
and `gh` is not installed, so no helper could have stored anything.

## 11. Actions summary

**Changed on this laptop:**

1. The `~/Projects/Mori-OS/` directory tree (new, 27 clones) and git configuration *inside* those
   clones — `origin`, `upstream`, and `remote.upstream.pushurl` on 25 repositories.
2. **356 APT packages installed** under the approval recorded in §8, in three groups: the compiler and
   packaging toolchain, the Qt6/Skia-facing development libraries the desktop components need, and the
   Wayland/input/drm server-side libraries. `apt-get install` ran with no removals, no upgrades, and
   no package errors. Disk use rose from 6.5 GB to 7.7 GB.
3. `sudo apt-get update` refreshed the package index (no source, key, or pin was added or edited).
4. Two new documentation files and one script, staged but **uncommitted** on `mori/dev-environment` in
   `mori-os`.

**Deliberately not changed:** `/etc`, APT sources and keys, pinned packages, systemd units, user
sessions, the running compositor and display manager, and every one of the 24 installed Cutefish
packages — none was removed, replaced, upgraded, or reconfigured. No package was built, installed, or
published; no symlink bridge was applied; nothing was pushed, committed, or merged on GitHub; no
credential was written to this machine or to any file in the workspace.

**Rollback of the package install:** the **88** top-level names are in
`/tmp/mori-phase2/final-list.txt`; they pulled 268 further packages marked automatic, 356 in total.
To undo, `sudo apt-get remove` against that file and then `sudo apt-get autoremove` to drop the
dependencies nobody claims. It is not required for the desktop to keep working — nothing in that set
replaced or displaced a Cutefish component, and `apt list --upgradable` stayed at 0 throughout.

## 12. Exact next steps

In order, each reversible, none started without approval:

1. **Revoke the exposed credentials before anything else.** Delete the `ghp_…` classic token on GitHub
   and run `passwd`. Everything downstream assumes a secret that is already in a chat log is dead.
2. **Nothing to authenticate.** Decided in §10: the owner runs every `git push` from a terminal on this
   machine and no credential is stored, because the disk is unencrypted. `gh` was deliberately not
   installed. If agent-side pushing is ever wanted, use a passphrase-protected ed25519 key loaded into
   the existing ssh agent and added as a per-repository deploy key — not a token file.
3. **Commit the staged documentation** on `mori/dev-environment` in `mori-os` — 4 files, +282 lines,
   currently uncommitted because that choice was deferred. `git commit` only; no push.
4. **Review or merge the seven Phase 1 pull requests** on GitHub. Respect the ordering in §4:
   `mori-files#1` and `mori-settings#1` land before `mori-packaging#1` targets a live system.
5. **Decide `plymouth-theme`.** It is the only `versions` entry with no Mori repository, so
   `build.sh` cannot build the full set until it is either migrated or removed from `versions`.
6. **Build once, deliberately:** `mori-os/scripts/name-bridge.sh`, then
   `mori-packaging/debian/build.sh cutefish-toolkit`, inspect `mori-packaging/out/debian/`, and
   `name-bridge.sh --remove`. No `--install`, no `/usr` prefix, no ISO.
7. **Fill the three known dependency gaps when each is actually wanted** — `libmpv-dev` for
   `mori-video-player` (accepting the `libjack0` swap), the Rust tier for `mori-computer-use`, and a
   first build of `cutefish-ghostty-vt` to supply `mori-terminal`.
8. **Correct the Phase 1 documentation** where §7 found it wrong or unsafe: `~/mori` vs
   `~/Projects/Mori-OS`, the blind `apt install`, `-DCMAKE_INSTALL_PREFIX=/usr`, and `build.yml`
   hardcoding `github.com/cutefishos/...` at lines 62, 182 and 303 so CI builds upstream code rather
   than Mori's.
