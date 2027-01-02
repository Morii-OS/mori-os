# Mori OS 1.4.4

Mori OS 1.4.4 is the fourth stable release of the 1.4 desktop, and the first whose bug reports came
off a real screen rather than out of a description. Both dock faults were reported by a person
looking at the laptop this release was built on, and the before numbers below are counted out of a
picture of that desktop running 1.4.3. What is *not* claimed anywhere in this document is that 1.4.4
is running on that laptop: it is not. This release stops at the packages — see §"Built, not
installed".

**What this release is.** The three numbers on the Dock page become the pixels they name.
`EdgeSpacing` is the gap between the dock and the screen's edge at every thickness, and its minimum
is a dock standing on the edge. `BackgroundSize` takes its thinning off both sides, so the icons
stay in the middle of their glass as the number moves. `IconSize` keeps the row's spacing rule to
itself. Separately, an icon theme can brand the dock's launcher button by shipping an icon, and the
desktop installs on and selects the Mori-Mac theme, which holds a real bitmap at every size it
declares.

**What this release is not — said at the top, because it is the thing a reader needs first.** 1.4.4
is *not in the APT archive*. The signing half of the archive key is not on the machine this release
was cut from, so no `InRelease` was signed for it, the served `trixie-stable` index still says
`Mori-Version: 1.4.3`, and no installed machine has been offered 1.4.4 by `mori-update`. This tag,
its release page and the packages attached to it record the release **as code and as a build**, and
§"Publishing and signing" says exactly what has to run to turn it into an update. Nothing in this
document should be read as a claim that the archive carries it.

It is **not** a new major desktop and it is not `1.5`. The session, the login path, the Control
Center, the fonts, the wallpapers and the boot splash are carried forward from 1.4.3 unchanged. The
Qoder login item is deliberately absent from this release's claims: it was not re-tested for 1.4.4,
and 1.4.4 does not say it fixed it.

## What this release is

| | |
|---|---|
| Product | Mori OS 1.4.4 — read out of the packaging tree: `versions` says `cutefish-desktop 1.4.4`, the top stanza of `debian/cutefish-desktop/debian/changelog` is `1.4.4`, `debian/release-info` says `version: 1.4.4`, `channel: stable`, `suite: trixie-stable` |
| Packages built from the release commits | `cutefish-compositor 1.0~git20270102124300.2fa9f70-1`, `mori-mac-icon-theme 1.0~git20270102132457.d3d2a58-1` |
| Base | Debian 13 trixie, **amd64 (x86_64) only**. No ARM path, script or package string was introduced |
| Suite / component staged | `trixie-stable` / `main` |
| Archive | **not published**. Served tree is still branch commit `cfcebb78cfcf6ab5900f78db0707f0c437675c25` with `Mori-Version: 1.4.3` |
| Code merges | mori-compositor `edebfc0` (PR #21), mori-packaging `5f21591` (PR #18) and `ea83ff0` (PR #20), mori-mac-icons `d3d2a58` (PR #1) |
| Release builds | compositor CI runs `53299002321` (branch) and `53299673144` (main, green on the rerun), both success; packaging CI run `53299690017` — see §Tests and gates for what each job did and which were still running at tag time |

### The commits this release is built from

| Component | Commit | Branch | What it contributes |
|---|---|---|---|
| mori-packaging | `b4cf050` → `8685cd0` → `9f31ed4`, merged `5f21591` | `mori/1.4.4` | 1.4.4 version metadata, the release prose, the new `mori-mac-icon-theme` package and its place in the metapackage |
| mori-packaging | `0945723`, merged `be0dd79` | `mori/1.4.4-launchpad-note` | the `/etc/default` comment, rewritten for a compositor that reads the theme |
| mori-packaging | `10fab26`, merged `ea83ff0` | `mori/1.4.4-theme-gate` | quoting and `.SHELLFLAGS` on the theme audit recipe (§The build gate that was not) |
| mori-compositor | `5426fce` → `feab23c` → `2fa9f70`, merged `edebfc0` | `mori/1.4.4-dock` | the dock geometry fix and the theme-addressable launcher button |
| mori-mac-icons | `8f5416e` | `main` | the theme itself: `icons/Mori-Mac`, `tools/verify-theme.py`, the packaging helpers |
| mori-mac-icons | `c043543`, then `ae60848` merged `d3d2a58` | `mori/1.4.4-theme-gate` | the corrected `/etc/default` wording, and `verify-theme.py` exiting nonzero on a mismatch |

Everything else was read from its default branch by the release build, unchanged from 1.4.3.

## What changed since 1.4.3

### 1. The placement slider is the gap it names

`EdgeSpacing` positioned the dock by a centre taken from the container the base icons once drew —
`edgeSpacing + kBaseBackgroundSize/2`, i.e. `+ 43 px`. That middle is the right anchor for the
container the 54 px icons drew and for nothing else: a thinner container hung below that middle, so
at its minimum the dock did not reach the bottom edge, and a thicker one was pushed up onto the edge
and lost its gap.

On the machine that reported it — icons 47, background 59, placement 0 — the old rule put the
container's own edge 13.5 px off the bottom of the screen and **the glass 17 px off it**, because the
window keeps room around the glass for its shadow. Two numbers, both true of one desktop, and only
one of them is what a person is describing when they say the dock floats. The release notes are
written in the visible one.

`DockMetrics::containerEdgeFromScreen()` now returns the container's edge as the gap itself, so the
number is the distance from the dock to the screen's edge at every thickness and its minimum is a
dock standing on the edge. Asserted by `DockMetricsTest.TheContainerSitsOnTheGapItNames` and, against
a real shell, `ShellComponentsTest.TheContainerSitsWhereThePlacementSliderPutsIt`.

### 2. The background keeps its icons in the middle

A background thinner than the icons' own dock spent the whole difference on one side. At the shipped
47-in-59 the row stood **5 px from one edge of its glass and 7 px from the other**; at 78 it stood 8
and 16. So dragging the background size slid the icons inside their own glass, which is the opposite
of what that control's own page says it does.

`forSizes()` now shares the ground between the row and the two container edges in equal halves, keeps
the running indicator's room under the row, and gives the dot's gap up first as the container closes
to its floor — a dot against an icon is still a dot, a dot cut in half is not. Two exceptions are
deliberate: where the room is an odd number of pixels the last one goes to the side the shipped dock
already had more of, and at the container the icons draw for themselves the old insets are returned
unchanged, so **an upgrade of the dock nobody resized moves no pixel** (checked for icon sizes 8
through 220). Asserted by `DockMetricsTest.TheIconsStayInTheMiddleOfTheirGlass` and
`ShellComponentsTest.TheContainerKeepsTheSameGroundAtBothEndsOfItsRow`.

### 3. An icon theme can brand the launcher button

The dock's launcher button was read by file path — `shell/launchpad.svg` inside
`cutefish-compositor` — so the only way to give it your own art was to overwrite a file the
compositor owns, and dpkg reverted that at the next upgrade. The button now looks the name `launchpad`
up in the current icon theme through `cutefish::ui::themeIconPath()` and falls back to the shell's own
drawing when the theme has nothing to say, so shipping `apps/<size>/launchpad.png` is enough.
Asserted by `ShellComponentsTest.TheLauncherButtonTakesTheThemeThatBrandsIt`, which builds two
temporary icon themes — one that has the name and one that does not — rather than editing a system
directory.

### 4. The desktop installs on the Mori-Mac icon theme

New source package `mori-mac-icon-theme`, built from project `mori-mac-icons`
([Morii-OS/mori-mac-icons](https://github.com/Morii-OS/mori-mac-icons)), added to `versions` at 1.0
and to the `mori-desktop` `Depends` list, so a 1.4.3 machine pulls it in on its next upgrade.

* **Fixed-size by construction.** `index.theme` gives each of its ten directories a contiguous
  `MinSize..MaxSize` band (1-19, 20-23, 24-25, 26-44, 45-56, 57-72, 73-110, 111-192, 193-384,
  385-512) and every declared size holds a bitmap of exactly that pixel size. The dock's 47 px request
  therefore lands on a 48 px bitmap and the magnified 64 px hover on a 64 px one, instead of a smaller
  icon stretched by the loader. `debian/rules` runs `python3 -I tools/verify-theme.py` during the
  build, so a size directory holding a file of another size fails the package — **that sentence was
  not true until this release fixed it**, and §5 says what made it untrue and what was measured after
  the fix. The audit of the tree that ships reads `2170 files checked, 0 mismatched`.
* **Selection that respects the person.** `postinst` sets `Appearance/IconTheme=Mori-Mac` for accounts
  that have never chosen a theme, and for accounts still on the stock `Cutefish` theme the first time
  this package is installed — once, remembered in `/var/lib/mori-mac-icon-theme/seen-accounts`.
  Anyone who picks a theme in Settings afterwards keeps it. The write happens from a child process
  that has dropped to each account's uid, so `~/.config/cutefish/services.conf` keeps its owner.
  `/etc/xdg/autostart` covers accounts created later, and `postrm` returns accounts to a theme that
  exists rather than to a directory that has been removed.
* **`LAUNCHPAD_OVERRIDE` is off by default.** `/etc/default/mori-mac-icon-theme` can still copy the
  theme's own `launchpad.svg` over the compositor's file for a machine running a compositor older than
  1.4.4. It is opt-in because that file belongs to another package, and a backup is kept.

**About the artwork.** Four icons — folder, trash, trash-full and the Qoder tile — are original to
this theme and MIT-licensed, with a retained source SVG for each. The remaining ~113 are resampled
copies of Apple's macOS artwork taken from a community dump that publishes no licence for its PNGs.
`debian/copyright` records those files `License: no-license-granted`, individually, and the package
changelog states that anyone re-publishing this package or putting it in an image distributed to
others has to clear that set or drop `icons/Mori-Mac` and rebuild from the originals. It ships as the
default here because the person who chose this trade-off is the only person this OS runs for, on a
machine he owns, and the alternative — packaging the theme and leaving the licence question for a
reader to guess at — is worse.

### 5. The build gate that was not

`mori-mac-icon-theme` was described, in its own `debian/rules` comment, as failing the build if a size
directory ever held a file of another pixel size. When the 1.4.4 package was built the claim was
checked and it was false twice over, and the second failure is the kind that hides for years:

* `rules` passed `$(CURDIR)/icons/Mori-Mac` to python **unquoted**, and this workspace lives under
  `Desktop/Mori OS`. make split the path at the space, so the audit looked for `index.theme` under
  `/home/cosmire/Desktop/Mori`, printed `no index.theme under /home/cosmire/Desktop/Mori`, and the
  build went on to produce a package. Both of the first two 1.4.4 theme builds logged exactly that
  line and both "succeeded".
* Even with a path that exists, the recipe ends in `| sed -n '1,4p'`, and debhelper runs a recipe line
  with `/bin/sh -c`, whose exit status is the last stage's. `sed` returns 0. And
  `tools/verify-theme.py` itself counted mismatches, printed them, and **exited 0 regardless** — so
  there was never a nonzero status for the pipe to swallow.

Fixed in `10fab26` (quoting, plus `SHELL := /bin/bash` and `.SHELLFLAGS := -o pipefail -ec`, and a
`sed` window that selects the audit block rather than the first four lines) and `ae60848` (the script
now exits with the audit's verdict). Measured after both, on this machine:

| Check | Result |
|---|---|
| Audit inside the real build | runs against `…/mori-mac-icon-theme-1.0~git20270102132457.d3d2a58/icons/Mori-Mac` and prints `2170 files checked, 0 mismatched`; the package builds |
| Positive case | the extracted payload of that package, audited by hand: exit **0**, `0 mismatched` |
| Negative case | the same payload in a scratch copy with a 32×32 header planted over `apps/48/system-settings.png`: `MISMATCH apps/48/system-settings.png: dir says 48, file is (32, 32)` → `FAILED: 1 of 2170 files are not the pixel size their directory declares`, exit **1** |
| Mechanism, A/B | the identical failing pipeline under `.SHELLFLAGS := -o pipefail -ec` → `make: *** [Makefile:4: check] Error 1`; under `/bin/sh -c` (what debhelper ran before) → **rc 0**. One failing audit, one build that stops and one that silently ships |

Nothing about the artwork was wrong — the 2170 files were already the sizes their directories declare,
which is why the defect was invisible. The theme's fixed-size property is a fact about the tree that
ships and now also a gate that can actually break it. The two `mori-mac-icon-theme` files built earlier
in the day, `…8f5416e-1` and `…c043543-1`, were **not** audited by their builds; they were audited by
hand afterwards, and neither should be installed — the release page carries `…d3d2a58-1` only.



The two packages this release carries were built from the release commits on the laptop that
reported the bugs, and they were deliberately **not** installed on it. The person who owns that
machine asked to install and test it himself, so the release stops at downloadable artifacts. That
means nothing in this section is a measurement of an installed 1.4.4, and no claim below depends on
one.

What was checked without touching the system's package state — the machine's real before-state, and
the version strings, which is the one way a manual install can do lasting damage:

| | |
|---|---|
| Before-state of that laptop | `cutefish-compositor 1.0~git20270101111838.520de0d-1+ci20270101112013`, no `mori-mac-icon-theme` package; the Mori-Mac theme present only as a hand-placed copy in `~/.local/share/icons/Mori-Mac` (with `Mori-Mac-v1` alongside it) |
| Backups taken before any of this | `morios/backups/pre-1.4.4-20270102-175018/` holds `dpkg-list.txt`, `services.conf`, `shell.conf` |
| Why the packages are `1.0~git…` and not `1.0-1` | `dpkg --compare-versions`: `1.0-1` is **not less than** `1.0~git20270102124300.2fa9f70-1`, and it is not less than even `1.0~git20990101000000.0000000-1` either. A plain `1.0-1` installed by hand therefore outranks every version the archive can later produce for this component, and `apt` would treat the machine as ahead of the repo forever — the updater would never offer a compositor again. The snapshot strings sort **above** the installed `…+ci20270101112013` build and **below** future archive builds, which is the only ordering a manual install on a machine that also follows the archive can use |
| Not verified | that the two packages install cleanly together on this machine. Nothing here says so; nothing here pretends to |

The one thing a manual install does change that is worth knowing in advance: **the dock fix is not
visible in the session that is running when the install happens.** `apt` replaces
`/usr/bin/cutefish-wayland` under a compositor that is already executing it, so the new geometry
appears at the next session start, not at install time.


## Tests and gates

| Gate | Result |
|---|---|
| compositor unit + shell suites | `183 passed / 186` locally under `ctest` with `tests/isolate.py` and `dbus-run-session`. Three failures are environmental and are the same three before and after the change: two need `gir1.2-gtk-3.0`, absent on this machine (`ValueError: Namespace Gtk not available`), and `auth_ui_test` passes on a rerun in the same isolated session. No geometry assertion failed |
| compositor CI | run `53299002321` on `mori/1.4.4-dock` at `2fa9f70`: **success**. The merge run on `main` (`edebfc0`, run `53299673144`) reached **185 of 186 passing** on attempt 1, the sole failure being `menubar_test`'s `SystemTrayTest.RegistersItemsAndReadsThem` at `tests/shell/menubar_test.cpp:421`, which waits for a `StatusNotifierItemRegistered` signal on an observer connection — a tray signal race in code this release does not touch, on a commit whose PR run had passed the same test. **The rerun says which reading was right: attempt 2 of run `53299673144` is `100% tests passed, 0 tests failed out of 186`, total test time 128.52 s, with `menubar_test` (#166) among them.** That is the whole of the evidence for calling attempt 1 a race rather than a regression: the same commit, the same runner recipe, one green and one red, and no dock file involved in either. The job's annotations also record `Cache save failed` and the Node 20 deprecation warning, which are CI plumbing and not test results |
| Local failures against CI | the three suites that fail locally for environmental reasons — `dnd_toolkit_test`, `xwayland_test` (both `ValueError: Namespace Gtk not available` without `gir1.2-gtk-3.0`, which CI's Debian 13 image carries) and `auth_ui_test` — **all three pass in CI on this commit**, which is what "environmental" was claimed to mean |
| the theme build gate | `verify-theme.py` exits nonzero on a mismatch and `debian/rules` propagates it: `2170 files checked, 0 mismatched` inside the build, exit 1 against a planted 32×32 in `apps/48`, and the A/B on the identical failing pipeline — `make: *** Error 1` under `-o pipefail -ec` versus **rc 0** under `/bin/sh -c`. See §5 |
| mori-os docs check | the repository's own `links, anchors, whose document this is` job, run `53304537881`: **success** on the notes commit |
| packaging metadata | `debian/ci/check-versions.sh` → **50 passed, 0 failed** (it caught a 218-character `feature:` line on the way); `control-syntax-check.sh` → **109 relationship fields across 29 control files**; `secret-scan.sh` → no secret key material, with its planted-token self-test passing; `identity-scan.sh` → **24 projects resolve under the Morii-OS organisation** |
| package builds | `debian/build.sh --snapshot cutefish-compositor` → `cutefish-compositor_1.0~git20270102124300.2fa9f70-1_amd64.deb`, 3.1 MB, from `2fa9f70` — the `mori/1.4.4-dock` tip that PR #21 merged into `main` as `edebfc0`. `mori-mac-icons` was built four times: `…1.0~git20270102121810.8f5416e-1` and `…1.0~git20270102130206.c043543-1` both with the audit silently reading a nonexistent path (§5), then `…1.0~git20270102132054.ae60848-1` on the fix branches, and finally **`mori-mac-icon-theme_1.0~git20270102132457.d3d2a58-1_all.deb`, 18 MB, 2263 entries, built from merged `main` with `2170 files checked, 0 mismatched` in its own log** — that is the file on the release page |
| packaging CI on `main` | run `53299690017` (`5f21591`, the PR #18 merge): **Package identity**, **Release gates**, **Changes** and **WebKit amd64** all completed successfully; **Debian 13 amd64** — the job that compiles the projects the run detected as changed on a clean Debian 13 runner (`build.yml` carries no arm64 entry by design) — was still running when this tag was cut, so no packaging CI verdict is claimed here for it. Run `53301130566` (`be0dd79`, PR #19) was cancelled as superseded before it started building, and run `53303541200` (`ea83ff0`, PR #20) was queued behind the first. On 1.4.3 the equivalent run ended red at the Repository/Index step for want of `APT_SIGNING_KEY`, and nothing about this release changes that |

## Publishing and signing

| | |
|---|---|
| Archive | **not published for 1.4.4.** `https://raw.githubusercontent.com/Morii-OS/mori-os/archive/debian` still serves `dists/trixie-stable/Release` from branch commit `cfcebb78cfcf6ab5900f78db0707f0c437675c25` with `Mori-Version: 1.4.3` |
| Why | `debian/publish.sh --sign` and `debian/ci/index-repository.sh` both need the secret half of the archive key. `docs/APT-KEY-CUSTODY.md` §2 places it in `GNUPGHOME=/root/.mori-keys/gnupg` on the build host; that directory does not exist on the machine this release was cut from, `gpg --list-secret-keys` is empty for both the user and root, and `mori-packaging` has no `APT_SIGNING_KEY` repository secret, so CI's Repository/Index step fails with `no APT_SIGNING_KEY` as it did for 1.4.2 and 1.4.3 |
| Not done instead | publishing an unsigned index (`mori-update` and `apt` both refuse one, and the failure is silent for anyone who does not read the log), regenerating the key (that is §5's primary rotation, and every installed system pins `7B5704606FCE451848A2787197CAE3EB68F8D844`), or pasting key material into a chat, an issue or a repository (§2 forbids all three) |
| What publishing still needs | the CI artifacts or the built debs for the whole 1.4.4 set, then on a host holding the key: `debian/publish.sh --sign trixie-stable repo/` followed by `debian/ci/publish-archive-job.sh` with `SUITE`, `ARCHIVE_REMOTE`, `ARCHIVE_BRANCH`, `ARCHIVE_PREFIX`, `APT_SIGNING_KEY` and `ARCHIVE_PUSH_TOKEN`. `trixie-nightly` is carried forward byte for byte by `debian/publish-archive.sh`, so a stable publish does not remove the nightly suite another machine follows |
| Attached to the release page | `cutefish-compositor_1.0.git20270102124300.2fa9f70-1_amd64.deb`, `mori-mac-icon-theme_1.0.git20270102132457.d3d2a58-1_all.deb` (GitHub writes the `~` of the version string as a `.` in asset names) and `morios-1.4.4-packages-SHA256SUMS.txt`, whose two hashes GitHub's own `api` digest fields independently agree with. These are **build artifacts, not archive content**: nothing signs them, and `mori-update` never sees them |

## Not seen, and not claimed

* **No picture of the fixed dock.** The after numbers are asserted by the suites, and they are not
  read out of a photograph of 1.4.4 running. A headless compositor cannot be photographed at all:
  `cutefish-screenshot` asks `org.cutefish.Screenshot` over the session bus
  (`src/tools/screenshot.cpp:94-99`), and a compositor started with `--no-drm` registers no shell bus
  names (`src/core/compositor_shell.cpp:915-941`), that one among them. There is no nested or X11
  backend. The only desktop available to photograph on this machine was the one already running 1.4.3,
  which is a picture of the bug, not of the fix.
* **The before numbers are one machine at one setting.** 47 px icons in a 59 px background,
  `EdgeSpacing=0`, `IconSpacing=4` — the settings the bugs were reported against. Another install's
  gap is its own measurement.
* **No 1.4.4 image, no 1.4.4 guest boot, no upgrade run from an archive.** There is nothing to upgrade
  from: the archive does not carry 1.4.4. Consequently nothing here is a measurement of a
  1.4.3 → 1.4.4 `dist-upgrade`, and the version-ordering question that a real publish raises is
  untested.
* **Nobody has looked at a 1.4.4 dock yet.** The packages are uninstalled on every machine, including
  the one this release was cut on, so the first-hand report of what the fixed dock looks like at
  placement 0 does not exist as a record yet. It is the maintainer's own to make after his next
  session start, and it belongs in these notes when it does.
* **No Qoder login claim.** Not re-tested for this release; not listed as fixed by it.
* **Screen-reader, high-contrast and multi-monitor behaviour** were not tested for these changes. The
  dock geometry is asserted per output in the shell suite, but no second physical display was attached.

## Getting it

There is no 1.4.4 to receive from the archive yet. An installed machine still reads:

```
$ apt-get update && apt-cache policy mori-desktop
  Installed: 1.4.3+git20270101084524.7a1720a+ci20270101112013
  Candidate: 1.4.3+git20270101084524.7a1720a+ci20270101112013
```

The archive an installed system reads is

```
URIs: https://raw.githubusercontent.com/Morii-OS/mori-os/archive/debian
Suites: trixie-stable
Components: main
Architectures: amd64
```

and it arrives from the `mori-archive-keyring` package rather than from the image, so moving the
archive is an update rather than a reinstall — which is also why an unsigned publish is worse than no
publish: every machine would refuse it, and the reason would be in a log nobody reads.

To check the packages attached to this release:

```
curl -fsSLO https://github.com/Morii-OS/mori-os/releases/download/morios-1.4.4/morios-1.4.4-packages-SHA256SUMS.txt
sha256sum -c morios-1.4.4-packages-SHA256SUMS.txt
```

Those two `.deb` files are the release commits built by `debian/build.sh --snapshot` on the
maintainer's own machine. They are **not authenticated by anything Mori trusts** — no signature, no
archive entry, no `InRelease` — and they have not been installed anywhere, so the checksum above is
the only thing standing between the release page and a tampered file.

One naming quirk to expect: the packages are versioned `1.0~git…` and GitHub rewrites `~` to `.` in
release asset names on upload, so the files this release serves are
`cutefish-compositor_1.0.git20270102124300.2fa9f70-1_amd64.deb` and
`mori-mac-icon-theme_1.0.git20270102132457.d3d2a58-1_all.deb`. The `Version:` field inside each file is
unchanged, and `morios-1.4.4-packages-SHA256SUMS.txt` names them as served. Install them on a machine
you own, with its `dpkg -l` list and `~/.config/cutefish/` copied aside first:

```
sudo apt install ./cutefish-compositor_1.0.git20270102124300.2fa9f70-1_amd64.deb \
                 ./mori-mac-icon-theme_1.0.git20270102132457.d3d2a58-1_all.deb
```

Use `apt install ./file.deb` rather than `dpkg -i` so the dependency on `cutefish-compositor`'s own
requirements is resolved from the archive the machine already trusts. Then start a new session — the
running compositor keeps the old binary. The icon theme's `postinst` selects Mori-Mac only for
accounts that never chose a theme or were still on stock `Cutefish`; if your account has already
picked one, set it in Control Center → Appearance, or check `[Appearance] IconTheme` in
`~/.config/cutefish/services.conf`. To undo it: `sudo apt remove mori-mac-icon-theme` returns
accounts to a theme that exists, and the compositor goes back on the next archive update only if its
version still ranks above the installed one — which is why the attached versions are the `~git` ones
(§Built, not installed).
