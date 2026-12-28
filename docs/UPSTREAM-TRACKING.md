# Upstream tracking: what Mori takes from Cutefish, when, and what it decided to leave

Mori OS is a derivative of the [Cutefish](https://github.com/cutefishos) desktop. Mori's own code
and upstream's code live in the same histories, so a release needs a written answer to three
questions: where Mori branched, what it has taken since, and what it looked at and refused.
[Licences and attribution](../UPSTREAM_ATTRIBUTION.md) covers what Mori owes for what it takes; this
document covers how the taking is tracked, and is where the decisions are recorded.

## The process

A workspace of checkouts with two remotes each is what makes this possible; the layout and the
remote names are in [Local Development](LOCAL_DEVELOPMENT.md). Nothing here needs a bot, a service,
or a copy of upstream's repository inside Mori's.

1. **Fetch, on purpose.** `git -C <checkout> fetch upstream --tags --prune`. The status report never
   fetches by itself, so a report is made against refs somebody chose to bring in and a dead network
   cannot be read as "upstream has nothing new". `--fetch` does it inside the report when that is
   what is wanted.

2. **Ask what is there.** `scripts/upstream-status.sh` walks every checkout with an `upstream`
   remote and prints, per repository: the shared base commit and its date, how many commits Mori has
   added, and each upstream commit past that base marked as one of:

   | Mark | Meaning |
   |---|---|
   | `merged` | Mori carries it: a Mori commit on `main` names its object id |
   | `pending` | Mori has taken it onto a branch, not merged yet |
   | `declined` | a person wrote its object id into this document, so it was looked at |
   | `unreviewed` | nobody has decided yet — this is the queue |

   `merged` and `pending` come from the `(cherry picked from commit <id>)` line that step 4 writes, so
   the pairing survives a rename, a rebase, and a squash of the branch around it. `declined` comes
   from the object ids in this file: writing a decision down is what removes a commit from the queue,
   and the report cannot claim a commit was reviewed if no reason for leaving it out is readable.

3. **Decide, per commit.** Take it, leave it with a reason recorded in this document, or leave it
   unreviewed because it needs a decision nobody is ready to make. An upstream commit is not refused
   silently and it is not taken silently.

4. **Take it with the record attached.** One branch per release per repository, from Mori's `main`:

   ```shell
   git switch -c mori/upstream-1.2.0 main
   git cherry-pick -x 1140e1204f21f9ba75d1221a5c87db1da2d8cf66
   ```

   `-x` is not optional and neither is the cherry-pick: `git cherry-pick` re-applies one commit's
   change with upstream's author, date and message, which is what keeps `git log` and `git blame`
   naming the person who wrote the code. Reimplementing or copy-pasting a fix loses that. Mori's
   own changes to the same files stay — a port that would replace a Mori file wholesale is a
   conflict to resolve, not a shortcut.

5. **Check four things before calling it integrated**, and write the answers in the table below:
   * *licence*: the change is offered under the licence of the repository it came from, so a port
     adds no new obligation — unless it carries a new third-party file, which is checked by reading
     the diff and by `git show --name-only` for `LICENSE`, `COPYING`, `NOTICE` and `ThirdParty` paths;
   * *dependencies*: every new link target, `find_package`, `pkg_check_modules` or `Depends` field a
     port introduces must already be required by Mori's own build or packaging, or be added on purpose
     and built;
   * *compatibility*: the files the port touches exist in Mori's tree under the names upstream used,
     and Mori has not renamed or changed the behaviour of what the port now calls;
   * *tests*: a port that brings its own tests is accepted only with them run, and a port that changes
     a file Mori has also changed is accepted only after the surrounding page or component still
     builds and its own tests pass.

6. **Build and test it.** `mori-packaging/debian/build.sh <project>` for the package, and the
   component's own `ctest` for the tests. Mori CI is what makes a branch count as built, because CI
   takes each repository's dependencies from `main`: open the pull request, and the `pull_request`
   run compiles the branch and runs its tests against the dependencies as Mori ships them. That
   ordering is load-bearing for ports that cross a repository boundary — see the order below.

7. **Merge, then re-run step 2** and check the commit reads `merged`. A branch that is not merged is
   a port Mori does not have: it ships nothing, and it is recorded as pending rather than shipped.

Two rules this process exists to enforce. **Mori ships upstream changes through Mori's own signed
APT repository**: a Mori installation never gains an unverified Cutefish package source, so a person
on Mori 1.1 receives an integrated upstream fix from `mori-os`'s archive, under Mori's key, through
`mori-update`. And **attribution is not branding**: a port keeps upstream's author, message, licence
headers and object id, and no pass that renames Cutefish things may touch them
([what that covers](../REPOSITORY_MAP.md), [what is owed](../UPSTREAM_ATTRIBUTION.md)).

## Mori's base, as reported on 2026-12-28

`scripts/upstream-status.sh` against the workspace, from upstream refs fetched the same day with
`--filter=blob:none` — commits and trees only, which is all a comparison needs and why a WebKit
history costs nothing to check. 24 checkouts have an `upstream` remote and a fetched `upstream/main`;
`mori-os`, `mori-screenshot` and `mori-documentation` do not, the last two being README-only
placeholders with no upstream project to compare against.

Ten repositories had upstream commits Mori does not have. They are all listed below, so the count and
the tables add up to twenty:

| Checkout | Upstream project | Base commit | Base date | Mori commits | Upstream commits |
|---|---|---|---|---|---|
| `mori-toolkit` | cutefish-toolkit | `ffbc7e715dee` | 2026-12-09 | +8 | 4 |
| `mori-packaging` | packaging | `95dba081811c` | 2026-12-24 | +16 | 4 |
| `mori-compositor` | cutefish-compositor | `0419151a95a7` | 2026-12-24 | +12 | 2 |
| `mori-framework` | cutefish-framework | `9c61873bfd63` | 2026-12-21 | +4 | 2 |
| `mori-computer-use` | cutefish-computer-use | `785bf14844d4` | 2026-11-14 | +4 | 2 |
| `mori-webkit` | cutefish-webkit | `81dfa555807d` | 2026-12-24 | +4 | 2 |
| `mori-core` | cutefish-core | `edf144f340b4` | 2026-12-24 | +10 | 1 |
| `mori-files` | filemanager | `1e7ae3025649` | 2026-12-23 | +4 | 1 |
| `mori-settings` | settings | `2b1163e93278` | 2026-12-21 | +11 | 1 |
| `mori-terminal` | terminal | `3189cbdf59fa` | 2026-12-24 | +6 | 1 |

Fourteen more had nothing upstream past their base: `mori-calculator`, `mori-calendar`, `mori-clock`,
`mori-disk-utility`, `mori-display-manager`, `mori-icon-theme`, `mori-installer`, `mori-preview`,
`mori-qt-plugins`, `mori-system-monitor`, `mori-text-editor`, `mori-video-player`, `mori-wallpapers`
and `mori-xdg-desktop-portal`.

`mori-boot-theme` reports a failure rather than a count: its `main` and `cutefishos/plymouth-theme`'s
`main` **share no history**, because Mori wrote its own boot theme instead of migrating upstream's —
which is also why that upstream repository's licence gap, recorded in
`mori-packaging/debian/plymouth-theme/MISSING.md`, does not apply to what Mori ships. The report is
right to call it a problem: without a common commit there is nothing to diff, so a future upstream
boot-theme fix cannot be found this way and has to be looked for by hand.

## Taken for Mori 1.2.0

All seven were cherry-picked with `-x` onto a `mori/upstream-1.2.0` branch in the named repository,
which preserves upstream's author (`reionwong`) and message. As of this writing they are **pending**,
not merged, and they ship in nothing until the pull requests are merged and Mori's archive is
republished from `main`.

| Upstream commit | Repository | What it fixes | Mori commit | Branch |
|---|---|---|---|---|
| `e0071a36f7121520a4c178fa0cdc1e3adc9cd32a` | mori-toolkit | character fallback built its font list once, so fonts a program registered or unloaded later were never consulted; `src/ui/text_context.cpp` now follows fontconfig's live list, with `tests/text/font_fallback_test.cpp` as a new target | `53b8038` | `mori/upstream-1.2.0` |
| `66cca9387b6fb4054b6923ac68abddfddfd0552a` | mori-files | a press on an already-selected item collapsed the whole selection when it turned out to be a drag, and a reload that reordered rows left the selection naming other files; `src/views/folderview.cpp` defers that to release, extends `tests/shortcut_test.cpp` | `a7a56b7` | `mori/upstream-1.2.0` |
| `263de86ac4e396c95d19fc889e7a41155e3ce242` | mori-terminal | a shell that redraws its prompt in place (`ble.sh`) was marked as a fresh `A` prompt, so the terminal lost the click-to-cursor mapping; the integration emits `P` and `lib/terminal.cpp` reads the click options of `P` marks too, with a new test in `tests/logic/shellintegration_test.cpp` | `004d565` | `mori/upstream-1.2.0` |
| `1140e1204f21f9ba75d1221a5c87db1da2d8cf66` | mori-compositor | the volume and brightness bar restarted an animation per change, so a key held down made it stutter; `src/shell/osd/level_track.cpp` glides toward the target once per frame instead, extending `tests/shell/shell_components_test.cpp` | `bb03399` | `mori/upstream-1.2.0` |
| `bdbfbc5d9f76db70b3ff753f94240346c0b94534` | mori-framework | PackageKit's restart-needed was one system-wide flag rather than a per-installation state, so a transaction on one root could demand a reboot on another; `clients/packagekit/{updates,transaction}.*`, with `clients/packagekit/tests/updates_test.cpp` | `9f69063` | `mori/upstream-1.2.0` |
| `60d51bc5b8f078bdf02e86c9161fa7ba614c00c4` | mori-framework | adds `OutputModel::logicalSize()`, `snapPositions()`, `setPositions()` and `Snap`, so a display can be nudged to sit flush against another and several position changes can go out as one request instead of one per move; `clients/display/{output_model,screen}.*` with `clients/display/tests/output_model_test.cpp` | `071a1ab` | `mori/upstream-1.2.0` |
| `af7816e4c4ed0f44afbb34aed36d8de6eacf1cf3` | mori-settings | the Displays page gains `src/pages/display/displaymap.{h,cpp}`: outputs selected and arranged by dragging their previews, snapped with the framework port above, plus the 22 translation files and the `.pot` upstream shipped | `2ea8bc1` | `mori/upstream-1.2.0` |

**Licence.** None of the seven adds a third-party source file, so no new licence enters Mori with
them: each stays under its repository's terms — BSD-3-Clause for toolkit, files, compositor, framework
and settings, MIT for terminal — with upstream's `SPDX-FileCopyrightText` headers untouched. Verified
file by file: `git show --name-only` lists no `LICENSE`, `COPYING`, `NOTICE` or `ThirdParty` path in
any of the seven.

**Dependencies.** Six of the seven add none. The toolkit port's new test target links
`PkgConfig::Fontconfig`, which `mori-toolkit/CMakeLists.txt` already declares `REQUIRED`, and its
`tests/CMakeLists.txt` line is part of the port. Nothing in the seven adds an APT dependency, a
`find_package`, or a fetched third-party tree.

**Compatibility.** Every touched path exists in Mori's tree under the name upstream used — including
`shell-integration/bash/cutefish-terminal.bash`, `po/cutefish-settings.pot` and the `cutefish-*`
library and target names, which are behavioural names Mori keeps rather than branding
([Architecture](../ARCHITECTURE.md) carries the table). Six of the seven touch no file Mori had
changed since the base; the seventh, the toolkit port, shares `tests/CMakeLists.txt` with Mori's
`c843c53` and applied as its own added block without conflict. What the ports *call* was checked
against Mori's tree rather than assumed: the compositor glide uses `ui::FrameClient`'s constructor,
`isTicking()`, `startTicking()` and `tick()`, all in Mori's `src/ui/frame_client.h`; the file-manager
port reads `ContentsChange::{reordered,added,removed}`, which Mori's `src/model/foldercontents.h`
carries; the settings port needs the framework port, as below. `mori-settings` globs its page sources
(`CMakeLists.txt:30`), so the port's two new files are built without a CMake edit.

**Order the ports have to be merged in.** Mori CI takes each repository's dependencies from `main`,
so a branch is invisible to the repository that depends on it until it is merged:

1. `mori-framework` first. The settings port calls `OutputModel::logicalSize()`, `snapPositions()`,
   `setPositions()` and `Snap::`, all of which the framework port `60d51bc5b8f0` adds. A settings
   build against an unmerged framework fails to compile, so the settings pull request is opened
   after that one merges.
2. `mori-toolkit`, `mori-compositor`, `mori-files` and `mori-terminal` are independent of one another
   and of the framework port; they can merge in any order.

**Build and test status.** Recorded as it stands on 2026-12-28, not assumed. Six of the seven ports
have been compiled and tested by Mori CI, on the `pull_request` run of the pull request named below —
the run that builds each repository against its dependencies as Mori ships them:

| Port | Repository | Pull request | Run | Job | Result |
|---|---|---|---|---|---|
| `53b8038` | mori-toolkit | [#9](https://github.com/Morii-OS/mori-toolkit/pull/9) | `52356315336` | `161936579310` | passed, 775 tests, 0 failed |
| `a7a56b7` | mori-files | [#6](https://github.com/Morii-OS/mori-files/pull/6) | `52356322771` | `161936604314` | passed, 33 tests, 0 failed |
| `004d565` | mori-terminal | [#6](https://github.com/Morii-OS/mori-terminal/pull/6) | `52356323511` | `161936605767` | passed, 110 tests, 0 failed |
| `bb03399` | mori-compositor | [#9](https://github.com/Morii-OS/mori-compositor/pull/9) | `52356328643` | `161936622856` | passed, 183 tests, 0 failed |
| `9f69063` and `071a1ab` | mori-framework | [#8](https://github.com/Morii-OS/mori-framework/pull/8) | `52356330910` | `161936630947` | passed, 200 tests, 0 failed |

Those counts include the test target each port brought with it — the font-fallback, selection,
shell-integration, OSD, PackageKit and output-model tests — so each of the six is tested, not only
built. The logs are the `pull_request` runs of the branches in the table above, and a green run says
nothing about `main`: it says the branch builds.

The seventh, the settings display map `2ea8bc1`, is not compiled by Mori CI yet. Its pull request is
deliberately not open, because it calls the framework API the port in #8 adds and a run today would
fail at compile time for a reason that has nothing to do with the port itself. It goes up once
mori-framework#8 merges, which is the order recorded above.

None of this makes a port shipped. All seven are still **pending** rather than merged, and a pending
port is in no package Mori has published; step 7 is what changes that, and until it does, what Mori's
archive contains is `main`.

## Reviewed and not taken

Thirteen of the twenty upstream commits the report counted were reviewed and refused on 2026-12-28,
with the reason below — seven of them deferred to a later release because of what they cost to build,
two refused as visual-taste decisions for Mori to make, and two refused because they are not fixes at
all. The object ids here are what `scripts/upstream-status.sh` reads to report a commit as `declined`:
a row in this table is the only thing that takes a commit out of the `unreviewed` queue.

| Upstream commit | Repository | Why not |
|---|---|---|
| `6c8e76b97a6916f22db1ad47e849cb8795d8ec56` | mori-toolkit | 493 new lines (`wayland/file_transfer.cpp`) that let any client push dragged and copied files through the document portal. That is a new path by which bytes written by another process reach a Mori application, which is exactly the class of change Gate E was about, and it needs a security review of its own rather than a ride along with a release. Feature work, not a fix. Revisit with the portal work. |
| `acbf913abdb7b9a96ce10a2b3e92431f89bd97c9` | mori-toolkit | Moves the pinned Skia from `chrome/m156` to `chrome/m159` by rewriting `scripts/fetch-skia.sh`. Mori builds the toolkit against the pinned revision, so taking it means rebuilding and re-testing every rendered pixel of the desktop, icon-loading and text stack in a release whose test plan is the OTA path. Not nothing — not now. |
| `a40fb0b5fcc55ff173fd4821ddba9357dafe539d` | mori-toolkit | Popup glass saturation, refraction and blur values. A visual-taste change to Mori's own look, which the design rules and the identity work decide, not an upstream commit. |
| `5bc08f9663c3e73b1644b1dd4057a0e60d3852f2` | mori-compositor | The compositor half of the same style change; declined with it rather than shipped as half a look. |
| `5db7496e881c5856eef68b04cd3fad52613eb035` | mori-core | Stops ordinary application updates raising restart prompts. Mori 1.2.0's Software Update page does not ask PackageKit for the restart decision at all — it reads `RestartNeeded` from `org.mori.Services`, which `mori-update` derives from the signed index and the kernel — so this core change affects a path Mori no longer shows, while the equivalent behaviour Mori does ship is covered by the framework port `bdbfbc5d9f76`. Revisit if PackageKit-backed update UI returns. |
| `4cbd29415a72fbdfaabe0d8644bee122be845544` | mori-packaging | Labels nightly builds in `os-release`. Mori writes its own release identity (`mori-release`, and the `Mori-*` fields `mori-update` reads from the signed `Release` file), and an upstream `os-release` edit would change what the updater compares against on installed machines. |
| `557c89fe4af3a55e0e2d5c54667bd088c1580009` | mori-packaging | Switches `cutefish-computer-use` packaging to CMake. Mori's packaging tree for that component is already its own (`debian/ci/build-packages.sh` drives it), so the change does not apply cleanly to what Mori builds, and nothing in 1.2.0 needs it. |
| `db0c00bb3d112b5a15744c4b7fb0a3fb70c31061` | mori-packaging | Builds the WebKit package on arm64 by dropping branch protection. Mori 1.2.0 is AMD64-only and this release adds no ARM64 support or architecture placeholders, so this is refused on purpose rather than deferred: adopting it would put an architecture in Mori's packaging that Mori has not built, signed, or tested for that architecture. |
| `4116152c01a147c17008109745dd7c932943dc66` | mori-webkit | `WKMainRunLoop` woke the main loop for descriptors that had already been closed. A real fix in the port Mori ships, but it lives behind a full WebKit build: 1.2.0 does not rebuild WebKit, so taking it now would put an unbuilt, unsigned change into a release whose whole test plan is the upgrade path. Take it at the next WebKit rebuild. |
| `aceacb1de377b4f76707049ba98a5077d610d107` | mori-webkit | The network cache returned no file times on Linux. Same reason as above: it belongs to the next WebKit build, where it can be compiled and tested. |
| `e6b7586ab17819add71cdf8fa38651e509953ac8` | mori-computer-use | Rewrites `cutefish-computer-use` in C++ and deletes the Rust tree (48 files, `Cargo.toml` out, `src/*.cpp` in). That is not a fix to carry but a different program to adopt: it replaces what Mori has built and tested, and Mori's packaging of the component is its own. Decide it as its own piece of work, with the packaging half that upstream did in `557c89fe4af3`. |
| `9b3794b4c7d2babc7ee5a08eddfa043f84d3a1b2` | mori-computer-use | Upstream's own `.github/workflows/build.yml`. Mori CI is `Morii-OS/.github`'s reusable `build-component.yml`, which is what makes a green check on a Mori repository mean something about Mori; a component's private workflow is not taken. |
| `291b3751a774d5b400c93f5cad4b33abc1fe4c09` | mori-packaging | Adds `wl-clipboard` to the desktop metapackage's `Depends`. Nothing Mori ships calls it — the clipboard manager is in the compositor — and it would change the package set of every Mori install and ISO for a command-line helper. Revisit when a Mori feature needs it. |

## What to do with this document

A release adds a row here for every upstream commit it took and every one it refused, and the
`pending` marks from the status script are turned into `merged` by the merge. If a row is stale —
upstream force-pushed, or a declined commit was later taken by hand — step 2 says so, and the fix is
to the record, not to the report.
