# Mori OS 1.4.0 Release Candidate 1

Mori OS 1.4 is the release where the desktop stops describing itself part by part. One asset set
carries the Bloom from the boot splash to the About page; one Settings page owns the whole menu bar;
the Control Center, the pointer, the icons, the dock and every floating surface are arranged as
aspects of the same few decisions rather than as features with private numbers. And two things a
person would call broken stopped being broken: a machine that was told to remember a password now
remembers it, and unlocking is no longer a pause.

**This is a release candidate, and it is written as one.** `1.4.0~rc1` is built from the merged 1.4
branches by the same pipeline that builds a release, indexed, signed and published to the same suite,
so that what a candidate is can be checked rather than asserted. The tilde is Debian's way of saying
"this sorts *below* 1.4.0", so the real release supersedes this one by itself, with no forced
downgrade and no special case in the updater. What has **not** happened to this build is a person's
own laptop: every result below was measured in CI, in a disposable Debian 13 guest, or against the
published bytes. Physical-hardware acceptance is the developer's decision and is not claimed here.

## What this release is

| | |
|---|---|
| Product | Mori OS 1.4.0 Release Candidate 1 — `VERSION_ID="1.4.0~rc1"` read out of the built release package, not out of the recipe that writes it |
| Base | Debian 13 trixie, **amd64 (x86_64) only**. No ARM architecture, script, path or package string was introduced anywhere in 1.4 |
| Suite / component | `trixie-nightly` / `main` |
| Channel | `nightly` — the channel is derived from the suite a machine's apt source names, and a config claiming a different channel for that suite is refused (`mori-packaging` `5f84395`) |
| Release identity | stamped into `dists/trixie-nightly/Release` **before** it is signed, from `mori-packaging/debian/release-info`, so the prose an installed desktop shows about 1.4 arrives inside the archive signature |
| Signing key | primary `7B5704606FCE451848A2787197CAE3EB68F8D844`, signer `7C0B8F5FF26DC3C84C3CC6294C3F3EC1E23C384F`; the private key stays in the established custody home and appears in no repository and no CI secret |
| Notes link | `https://github.com/Morii-OS/mori-os/releases/tag/morios-1.4.0-rc1` — tagged `morios-1.4.0-rc1` because git refnames refuse a tilde |
| 1.2.0 / 1.3.0 | untouched. `morios-1.2.0` and `morios-1.3.0` releases, tags and published trees are exactly as they were; no tag was rewritten and nothing was force-pushed |
| State | built, tested, indexed, **signed and published** to `trixie-nightly` — archive commit `9e054d930018e7839a01ae5a7ab22ff603773656`, replacing `0818c80e…`; merge and release-page status in *Publishing and signing* below |

## What is in it

87 commits across ten repositories, plus three on the website. Grouped the way the desktop shows them.

### 1. The Mori Bloom is one asset set, and everything resolves it

Before 1.4 the mark existed as copies: one in the compositor's data, one in Settings' images, one
rasterised for boot, each redrawn by hand. `mori-toolkit` `6b5b710` made it one directory —
`data/brand/` — installed to `/usr/share/mori/brand` (`src/CMakeLists.txt:362`): nine SVGs (full,
symbolic and micro forms, each in automatic/dark/light), plus `geometry.json` and `tone.json`.
`src/ui/branding.cpp:13` names the install dir and a `/usr/local/share/mori/brand` fallback, so a
surface asks the toolkit which file to draw instead of carrying artwork.

The geometry was not invented here. The supplied reference images are the approved mark, and
`data/brand/PROVENANCE.md` records what the vectors were measured against them — petal arrangement,
proportions, internal folds, the six-fold symmetry, the monochrome rule (`mori-toolkit` `978ec8b`).
Light mode draws dark petals on a light ground, dark mode the reverse, and `e879569` is the fix that
makes that true in the fold's ink rather than only in the outline. `mori-settings` `45326ae` removed
the last copy in Settings; `mori-boot-theme` `4187c22` renders the splash and the GRUB theme from the
same set. `scripts/check-identity.py` fails a build that ships a mark the masters do not match.

### 2. The menu bar is a Settings page

`mori-settings` `985b61b` put the whole bar on one page, and `bed4650`/`cb09dcc`/`d26d24f`/`f6bcd65`
put the matching controls in the shell. The page edits ten indicators — `status`, `sound`,
`brightness`, `bluetooth`, `network`, `network-speed`, `battery`, `notifications`, `theme`, `clock` —
each with its own `MenuBar/Show…` key and the bar's own default beside it, in the bar's order, and a
corner radius that the bar, its menus, its panels and the Control Center all read
(`MenuBar/CornerRadius`, clamped to what a 32 px band can hold). Unset means the theme's radius, so
the slider shows a real number instead of zero. A bar that has not read its file yet says so rather
than drawing a default `f6bcd65`.

The Bloom sits where the account avatar used to be (`0260988`), and the band is a piece of glass
(`cb09dcc`) — a shell.conf that says off keeps the plates it had, so this changes nothing for anyone
who configured it.

### 3. The Control Center

`mori-compositor` `7018392` and `13b7fbd`. One panel for network, sound, brightness and power, built
from what this machine can actually reach: no Wi-Fi hardware means no Wi-Fi row, not a row that does
nothing. The bar's indicators live in it as well as on the bar, a menu can move inside the panel
without the panel closing, and the new rows are visually standing apart from the toggles they are not.

### 4. Fonts: the face and the weight belong to the session

`mori-core` `9163db5` and `mori-framework` `3e6cfc5` made text weight an appearance-service property,
and `mori-toolkit` `15abf56` carried it into every widget rather than the shell alone;
`mori-settings` `98a6715` made it a page. The design reference is SF Pro and the licence is the
reason Mori does not ship it — `mori-core/cutefish-services/appearance/FONTS.md` states the rule and
what ships instead: **Inter** under the SIL Open Font License 1.1 as the default sans, Noto Mono as
the fixed face, with fontconfig's own default answering when Inter is absent. A person who has
licensed SF Pro themselves can select it, because the family list is whatever fontconfig reports.
Nothing in 1.4 downloads, bundles or requires an SF Pro file.

### 5. The pointer, in two tones

`mori-icon-theme` `b2132b2f`/`e200ca9f` ship `Mori` and `Mori-dark` as drawn geometry — 34 shapes in
both tones, at 22/24/32/48/64 px — and `mori-framework` `30b3531` plus `mori-core` `e67fac6` let the
pointer follow the colour mode or be chosen apart from it, with `mori-settings` `e6f71f5` saying
which of the two is in force. `check-cursors.py` tests what was actually rendered, not what was asked
for.

### 6. Application icons are drawn, not photographed

`mori-icon-theme` `bb4e8912`: one canvas, one stroke width, one corner radius, one superelliptic
plate. The measurable consequence is that a bigger dock shows an edge instead of a blur.
`check-icons.py` runs 88 checks; `770915fb` made the geometry check run on a machine with no PIL, so
the gate cannot be skipped for want of a Python package.

### 7. The dock

`mori-compositor` `3ed1302`/`8b54bc4`/`6f13429` gave icon gap and container thickness their own
settings, read the legacy margin instead of keeping it, and stopped reserving spacing nobody chose;
`4c9ab3d` made a click ask the model what the window's state is, so a buried window comes back, the
window in the document goes away, and an application with several windows answers all of them;
`mori-settings` `4b4b7c4`/`acee08a` put the four numbers on the page and show the gap the icons are
actually drawn with.

### 8. Boot shows the Bloom for four seconds

`mori-boot-theme` `faab113`/`f4ac02c`/`2aafb45`: black 15 refreshes, 130 to open, 55 held, opacity
only, on pure black, ending on the mark itself; prompts park on the final frame and dim. Measured on
a real panel in a disposable guest rather than asserted from the script — two captures, both `ok` on
all six verdicts (field, rise, sequence, timing, geometry, master match, shape), ink drawn 1:1 at
464,115 px, worst raw difference 3/255, zero pixels off the master after fit. `mori-packaging`
`8989918` updated the theme package's description to say what the splash is.

### 9. Ten wallpaper designs

`mori-wallpapers` `13fc204`: **10 concepts × light and dark = 20 PNGs at 3840×2160**, each one
generated by `tools/render-concepts.py` from a single SVG per concept plus two tone tables — drawn for
Mori, not photographed, and the petal path data is copied character for character out of
`mori-toolkit/data/brand/mori-bloom.svg` (`concepts/motif.json`). Tone separation is the point: light
means run 194–238, dark means 24–66, and `tools/check-wallpapers.py` enforces six gates (pairs,
pixels, size, palette, tone, and *NOT-THE-MARK* — a wallpaper that had simply pasted the assembled
Bloom on it would fail). The manifest installs to
`/usr/share/backgrounds/cutefishos/wallpapers.json`; `d8c1e44`/`6fa23eb` made the tree configure with
no compiler present at all. `mori-framework` `adb967e` and `mori-core` `6016aa4` made a *concept* a
first-class value on the appearance service — `setWallpaperConcept`, `wallpaperConcepts`,
`wallpaperConcept`, `wallpaperConceptChanged` — so a client picks one design rather than juggling two
files, and `mori-settings` `46348e0` shows one tile per design, in the half the desktop is in.

### 10. A machine that remembers a password

`mori-packaging` `7fd260d` installs a place to keep one: `gnome-keyring` and
`libpam-gnome-keyring` as dependencies, the `org.freedesktop.secrets` D-Bus activation file, and the
PAM line that unlocks the login keyring with the password the person is already typing.
`mori-compositor` `73a115b` made the shell tell an empty keyring apart from no keyring at all, which
is the difference between showing nothing and saying something true.

### 11. One corner scale, owned by the toolkit

`mori-toolkit` `20c5924` put the radius scale in `ui::Theme` — small 8, medium 10, big 12, huge 14,
window 14, panel 16 — and made the build check it. `mori-compositor` `6742d97` and `mori-settings`
`13b3ac8` brought their surfaces onto it; eleven radii that had been written per file became six named
steps, so a look pack that changes the panel radius now moves the rows inside it too. The Alt-Tab
island (`src/switcher/switcher_view.h`, 36 / 22) is the recorded exception, not an oversight.

### 12. Software Update says what it means

`mori-packaging` `aaf0994`/`5f84395`/`0854773` and `mori-settings` `3ab8d99`/`7e6a5fd`/`a9e5388`. The
page names the channel this machine follows, and when an update is refused it quotes the updater's
own reason instead of the word "error" — blocked by channel, refused for size, no authority.
`0854773` counts the free space before an install can run out of it.

## Root causes of the defects 1.4 repairs

`docs/REGRESSION-COVERAGE-1.4.md` indexes all eleven known 1.2/1.3 defects against the test that now
fails if one returns. The three that cost a person the most:

**Install and Restart asked polkit the wrong question.** `CheckAuthorization` is
`(sa{sv}) s a{ss} u s -> (bba{ss})` — five arguments. Mori sent three, so dasbus raised a
`TypeError` *before any message was sent*, and the service folded that into the message a person
read: "no polkit authority on this bus". Measured against both this sandbox's polkit 0.105 and
Debian 13's `polkitd_126-2_amd64.deb` embedded introspection: identical five-arg signature. Two
related faults in the same call path: `process_start_time()` returned microseconds where polkit
expects `/proc/<pid>/stat` field 22, so live processes were refused as "process … has been replaced",
and `caller_uid()` returned `0` when the bus failed, which is fail-open. Fixed in `mori-packaging`
`6de4bbd`; verdicts are now five distinct constants and `authorize()` never treats *broken* as a yes.
The reason CI had never caught it: `debian/ci/mori-polkit-fake.py` declared the same wrong signature,
so the suite was **223 passed / 0 failed against a service that could not authorise anybody**. With
the real interface pinned, the same suite is 319/0, and Mori 1.3's call shape against the corrected
fake is 45/7.

**Unlocking waited for a display that shows nothing.** `setState()` begins a transition by forgetting
every presentation it had, and the secure barrier holds a session in *Unlocking* — input gated,
capture refused — until every output has presented a frame under the new state. Only
`DisplayRuntime::setPower()` reported outputs that owe no frame at all. A panel already off, disabled
or blanked, that did not change power state during the transition, therefore never answered: with the
lid closed the session stayed Unlocking until that panel woke, and the screen saver's `Lock` reply —
which waits on the same barrier — never returned. The animation and PAM were never the cause. Fixed
in `mori-compositor` `c4d7417`, claim sharpened by `b3b26be`: `QuietDisplaysOweTheSecureBarrierNoFrame`
and four session-lock tests.

**A saved credential had nowhere to go.** `org.freedesktop.secrets` had no provider, so
`OpenSession` failed and `SecretStore::openSession` answered every failure the same way — an empty
session, indistinguishable from a keyring the user left empty. The display manager already carried
`-auth optional pam_gnome_keyring.so`, and the leading dash means "say nothing when the module is
missing", so a fresh install never asked for a keyring password either. Fixed in `mori-packaging`
`7fd260d` and `mori-compositor` `73a115b`, and pinned not by a unit test but by the install gate:
`debian/ci/install-check.sh` asks the *installed system* for the dependency in the published index,
the activation file, the daemon binary and the PAM module beside the stack that names it.

## Measured

**Component suites, in CI, each at the commit 1.4 branches.** Every run below is the repository's own
`Build` workflow on Debian 13 trixie amd64, and every one is `100% tests passed, 0 tests failed`.

| repository | head | run / job | result |
|---|---|---|---|
| mori-toolkit | `20c5924` | 52697639264 / 163089164873 | 787 tests, 0 failed, 3 m 34 s |
| mori-settings | `13b3ac8` | 52699855424 / 163096346532 | 254 tests, 0 failed, 1 m 59 s |
| mori-compositor | `f3c70dc` | 52703591951 / 163108622612 | 185 tests, 0 failed, 4 m 30 s |
| mori-core | `6016aa4` | 52686318434 / 163052183054 | 34 tests in 12 ctest batches, 0 failed |
| mori-framework | `adb967e` | 52686321276 / 163052190937 | builds; the repository has no test harness |
| mori-icon-theme | `770915f` | 52642521351 / 162907583019 | 3 ctest + 88 icon checks + 34 shapes × 2 tones × 5 sizes |
| mori-boot-theme | `8c027ba` | 52686329745 / 163052217277 | 12 bitmaps + Plymouth 24.004.60 script, 18 functions |
| mori-wallpapers | `6fa23eb` | 52706307731 / 163117475884 | both jobs success, on a runner with **no C or C++ compiler** |

**Gate suites, run in the sandbox against the same trees:**

| suite | result |
|---|---|
| `debian/ci/test-mori-update.sh` | 113 passed, 0 failed |
| `debian/ci/test-mori-update-dbus.sh` (6 scenarios, real `dbus-daemon`, `setpriv`) | 341 passed, 0 failed |
| `debian/ci/test-publish.sh` | 109 passed, 0 failed |
| `debian/ci/check-versions.sh` (amd64-only, tag spelling, project resolution) | 49 passed, 0 failed |
| `debian/ci/control-syntax-check.sh` (new — see below) | 106 relationship fields across 28 control files |
| `debian/ci/release-gates.sh --ci` | 15 passed, 0 failed, 3 not run, of 18 (see below) |
| `debian/ci/workflow-artifact-names.sh` (new — see below) | ok, 3 workflows and 11 artifact steps, plus its own injected negative test |
| `debian/ci/upgrade-same-names.sh` (new) in a disposable Debian 13 | 16 assertions, 16 passed, 0 failed |
| `debian/ci/key-custody-check.sh` | 41 passed, 0 failed, production key untouched |
| `debian/ci/secret-scan.sh`, `identity-scan.sh` | clean; 24 projects resolve under `Morii-OS`, no Cutefish fetch host on any build or publish path |
| `scripts/check-design-tokens.py`, two `tests/design-token-drift.py` | ok |
| `mori-os/scripts/check-docs.sh` | ok: 25 documents, links and anchors resolve |
| Mori-Web `scripts/check-assets.py`, manifest, `verify-site.sh`, `render-matrix.sh` | 81 / 127 / 103 checks, 0 failed |

**Five gates 1.4 added, each because this branch actually hit the thing.**

`control-syntax-check.sh` (`mori-packaging` `35bee5a`) exists because the branch's first real build
died after 58 minutes in `dh_gencontrol` — `pkg-gencontrol: error: parsing package 'mori-desktop'
Depends field`. Root cause: five `#` comment lines had been written *inside* a `Depends:` continuation
(`7fd260d`). Debian control files have no comment syntax inside a field value, so dpkg read a comment as
a dependency name; a `#` at column zero *between* fields is a comment, which is why the mistake survives
eyeballing. Both halves were measured with Debian 13's `dpkg-gencontrol` against a synthetic package:
the correct placement parses, the continuation-line placement reproduces the build's exact error. The
new check unfolds every stanza in the tree and refuses in-field `#`, an empty field, a stray comma, an
empty alternative, an unreadable version relation and a bad architecture qualifier; four isolated
mutations each exit 1. It runs as a step in `Package identity`, so the failure costs seconds instead of
an hour.

`scratch-repository.sh` and the reworked `install` job (`d1d8519`) exist because the job that proves a
clean system installs the archive had never run on a push or a nightly — it was gated behind a signed
repository that CI cannot produce without a private key it deliberately does not have.

`check-versions.sh`'s tag-spelling rule and `debian/release-info`'s two spellings (`4765481`) exist
because `1.4.0~rc1` and `morios-1.4.0-rc1` cannot be written like each other: Debian needs the tilde to
sort the candidate below 1.4.0, and git refnames refuse the character.

`debian/ci/workflow-artifact-names.sh` (`0cf39c7`) exists because the `Repository` job could never have
downloaded anything. Its steps named the artifact they wanted as `packages-${{ matrix.arch }}`, in a job
that has no matrix — so GitHub Actions looked for an artifact literally called `packages-` and failed
with *"Artifact not found for name: packages-"* only after a 51-minute build. The template expression
expands to the empty string in a matrix-less job and the workflow stays valid YAML, so no linter objects;
the check is a dependency-free scan of every workflow in the tree that refuses a `${{ matrix.* }}` inside
an artifact `with:` block of a job that declares no matrix, and it is self-testing — it injects the exact
mistake into a copy and requires a refusal. Against this tree: *"ok 3 workflows, 11 artifact steps"*;
against the broken one it reported four failures at lines 533, 534, 540, 541.

The gate also proves the negative, which is the part that is easy to get wrong: a skipped gate and a
passing gate are different answers. `migration-test.sh` refuses to report success when its seed, its
target version or its runner is missing (`exit 2`, *"Refusing to report a migration nobody ran"*); a
pair whose old name still owns files is routed to `rename-parity.sh`, and a pending pair with the new
package absent is an error (*"expected exactly one mori-icon-theme_*.deb in …, found 0"*), not a pass.

**The gates that need a built package, run against one.** All three read the artifact rather than the
source tree, which is the whole point: 1.3.0's notes record a Software Update page that passed twelve
suites and reached no machine.

- `settings-update-page-check.sh` against the CI-built
  `cutefish-settings … _amd64.deb`: **35 passed, 0 failed** — the shipped binary names the D-Bus service
  and every release section the page reads.
- `mori-release … _all.deb`, file `usr/lib/os-release` inside the package: `VERSION_ID="1.4.0~rc1"`,
  `VERSION="1.4.0~rc1 (trixie)"`. The tilde survives, so a real 1.4.0 supersedes this by ordering alone.
- The whole gate set, counted. `release-gates.sh --ci` on this branch with a built artifact to hand:
  **15 passed, 0 failed, 3 not run, of 18**. The three that did not run are the three that cannot from
  a source checkout — `key-custody` needs the signing host's key home, `migration` needs a container,
  `install` is the packaging job's own run. The same script in CI (`Release gates`, run 52732683151):
  **14 passed, 0 failed, 4 not run, of 18**, the fourth being `settings-page (built)`, which reads a
  downloaded artifact and runs on a machine that has one. Seventeen gates was 1.3's number; 1.4 adds
  two rows to `release-gates.sh` — the workflow-artifact-names check below and `upgrade-same-names.sh`
  as what `migration` now runs when a release renames nothing.

**An installed 1.3 system upgraded to 1.4, in a disposable Debian 13.** 1.4 renames nothing — the
34 package names published for 1.3 are the 34 names 1.4 builds — so the release's upgrade question is
not "do the old names resolve" but "does a machine that already runs Mori come up on the new version
with nothing left half-configured". That was measured rather than assumed: a copy-on-write Debian 13
guest (a pristine trixie rootfs under an overlay, reset before the run) installed the 1.3 packages,
then ran `apt-get dist-upgrade` against an index holding **both** archives, which is how a published
suite actually behaves, since publishing keeps a suite's history instead of replacing it in place.
The run first decided for itself which question to ask: against these two archives every pair in
`debian/ci/rename-pairs.txt` is already *settled* — each `cutefish-*` name exists in the 1.3 archive as
a six-entry `oldlibs` stand-in owning zero payload files beside a `mori-*` name that owns it
(2416 files for the icon theme, 43 for the wallpapers, 7 for the Qt plugins) — so it reported that and
ran the same-name upgrade. **Sixteen assertions, sixteen passed, zero failed**: 27 packages unpacked
and 27 configured; `dpkg --audit` empty; `apt-get check` satisfied; `/usr/lib/os-release` read
`VERSION_ID="1.4.0~rc1"` afterwards with `PRETTY_NAME` naming the new release and `ID=mori`; every
seeded package moved off its 1.3 version — "unchanged across the upgrade: none", including
`cutefish-calculator`, a compiled application, so the transaction is not metadata alone;
`cutefish-icon-theme`, `cutefish-wallpapers` and `cutefish-release` survived on the upgraded machine as
stand-ins owning zero files while `mori-icon-theme` still owned at least the 2234 payload files it owned
before, which is what keeps a package Mori does not build able to name them; the `/usr/lib/os-release`
divert stayed recorded against `mori-release` and no divert pointed at `cutefish-release`; `mori-update`
and the archive keyring with its `/etc/apt/sources.list.d/mori-os.sources` entry were still installed;
and the content 1.4 adds was on disk afterwards — the wallpaper package's 33 files under
`/usr/share/backgrounds/cutefishos`, `bloom-aperture-light.png` among them, and the icon payload that
includes the `Mori` and `Mori-dark` themes.

The run is deliberately not the whole desktop: a full Mori install measures 1.9 GB unpacked, which the
sandbox's tmpfs cannot hold beside the artifacts this release needs. The whole-set clean install is
the packaging pipeline's `Install` job, and the desktop after an upgrade is what the release candidate
channel is for a person with a machine to look at.

## How the published bytes were produced

One pipeline run, from start to finish, and every number below is read out of it.

| | |
|---|---|
| Run | `mori-packaging` Actions run **52732683151**, workflow_dispatch on `mori/1.4` at **`7074b84`**, with `everything=false`, `publish=false`, `source-ref=mori/1.4` (2026-12-30 10:38 → 11:27 UTC) |
| Component heads it checked out | toolkit `20c5924`, settings `8fada5b`, compositor `72d2e64`, core `6016aa4`, framework `adb967e`, icon-theme `770915f`, boot-theme `8c027ba`, wallpapers `6fa23eb`, webkit `e300da5` (unchanged since 1.3, so its package is byte-identical to the one already published) |
| Jobs | `Package identity` ✓ · `Release gates` ✓ · `Changes` ✓ · `WebKit amd64` ✓ · **`Debian 13 amd64` ✓** (10:38 → 11:25) · **`Install amd64` ✓** (11:25:54 → 11:27:47) |
| `Repository` | reached the step that refuses, by design: both artifacts downloaded (*"Artifact download completed successfully"*), the index was built, and the job then stopped with *"no APT_SIGNING_KEY, and an unsigned archive is not something a Mori system can install from, so it is not published"*, after printing `==> mori-archive-keyring ships key 97CAE3EB68F8D844`. `Publish` skipped behind it, as it does on every run CI cannot sign |
| Artifact integrity | `packages-amd64` 94,634,300 B, sha256 `6dfa6be1e41f53d85edae53208e3097311259b7769baa39a30bfdade14c3b2b5`; `webkit-amd64` 82,113,730 B, sha256 `f42f4d87328c2deedbc0ae5215cb62a43d978d0d799884c9daa502307264b45f`. Both were re-downloaded to the publishing host and the digest GitHub Actions had recorded for each matched, byte for byte. What was signed is therefore the same tree CI built, not a reconstruction of it |
| Contents | 34 binary packages — 23 `amd64`, 11 `all`, **0 of any other architecture**, 0 ARM strings anywhere in the metadata — from 28 sources, with 28 `.dsc` and 52 orig/debian tarballs |
| Release identity read out of the artifact | `usr/lib/os-release` inside `mori-release_1.4.0~rc1+git20261230103809.7074b84+ci20261230104113_all.deb`: `PRETTY_NAME="Mori OS 1.4.0~rc1 (trixie)"`, `VERSION_ID="1.4.0~rc1"`, `ID=mori` |
| Version stamps | a component package names the last commit that touched its own sources, so `cutefish-compositor` reads `…f3c70dc` while the `mori-compositor` branch tip is `72d2e64`, and `cutefish-settings` reads `…13b3ac8` while that tip is `8fada5b`; in each case the commits between touch workflow and CI files only, so no package claims content it does not carry. The packaging-derived packages (`mori-release`, `mori-update`, `mori-archive-keyring`) are stamped differently and less precisely: their stamp is taken as `git log -1 -- debian/<package>`, and a CI checkout is shallow, so in CI that answers the branch head. `7074b84` did not touch `debian/mori-update` — `aaf0994` did — so for those three the named commit is an upper bound on the content rather than the last change to it. It is the branch tip either way, so nothing is claimed that was not built |

`7074b84` is the first head this pipeline finished green at, and it is one commit past the fix it
proved: `0cf39c7` (the artifact-name bug, above). One commit came after it on the same branch —
`0c14832`, the `release-gates.sh` wiring described under *Publishing* — and it touches only CI
scripts, so it changes no package content. The published rc1 is deliberately the bytes the *complete*
green run produced, and the validating run for the later head is **52743796111**.

One of its earlier attempts at that later head went red for a reason worth writing down: the
`live-archive` gate reads the *served* archive, and the publish below force-replaced that branch while
the job was downloading from it, so nine pool files 404'd mid-check. That is the gate working as
designed against a moving target, not a defect in the tree; the retry is the run named above.

## Publishing and signing

Signing and publishing happened in one order, on a host that holds the archive key and nothing else:
prove the key, prove the publisher, lay out the suite, prove every gate that can be proved on those
exact bytes, publish, then ask the *served* bytes whether a client accepts them.

**The key, and what it is allowed to touch.** `key-custody-check.sh`: **41 passed, 0 failed** — the
recorded fingerprint is the key every shipped client names, the secret lives in one home
(`7B5704606FCE451848A2787197CAE3EB68F8D844`, signing subkey
`7C0B8F5FF26DC3C84C3CC6294C3F3EC1E23C384F`, valid until 2027-12-27T12:00:00Z), no repository or CI
secret carries a private key, and a revoked key is refused before it can strand an archive. The
production keyring is only ever read.

**The publisher, against the packages this release ships.** `test-publish-archive.sh`, run with
`MORI_KEYRING_DEB` and `MORI_UPDATE_DEB` named for the 1.4 artifacts
(`mori-archive-keyring_1+git20261230103809.7074b84…`, `mori-update_8+git20261230103809.7074b84…`):
**43 passed, 0 failed** — a correct signed tree publishes, and each broken tree is refused *before* the
push: unsigned, signed by a key the image does not ship, signed by a key the shipped keyring does not
name, a key past its expiry, an index naming a file the tree lacks, a `.deb` that no longer hashes to
its index entry, an arm64 index, an arm64 `.deb`, an index whose entries lost their SHA256, no keyring
package at all, an absolute `--prefix`, an unknown option, too few arguments, an empty index.

**Laid out and signed.** `publish.sh --sign trixie-nightly` over those 34 packages produced *"signed
dists/trixie-nightly/InRelease with 7C0B8F5FF26DC3C84C3CC6294C3F3EC1E23C384F"* and *"trixie-nightly
(amd64): 34 packages"*; `gpg --verify` on the `InRelease` answers *Good signature*. The release prose —
`Mori-Version: 1.4.0~rc1`, `Mori-Channel: nightly`, the notes URL, the intro, nine features, three
improvements, three fixes — is written into `dists/trixie-nightly/Release` *before* it is signed, so
what an installed Software Update page displays about 1.4 arrives inside the archive signature. Tree:
34 pool `.deb` (23 amd64, 11 all, 0 other), `Release` sha256
`85b82b31a749201cd916dd6287beeca9be6e659d20b9df6b73b46967b969cdfa`, `InRelease` sha256
`c1176f03b3cbc464f37a287655e90d44f6d821b332f8f82576d42123cd956cfc`. Before signing, the host re-read the
**served** index and refused to proceed unless every binary name it lists is produced by this build —
*"coverage: all 34 served binary package names are produced by this build"* — because publishing
replaces an index, and a package a machine already has must not simply disappear.

**Every gate that could run on those bytes did.** `release-gates.sh --release`, with the artifacts in
place, the key home mounted and two archives named for the migration gate:
**17 passed, 0 failed, 1 not run, of 18**. The one that did not run is `install`, which belongs to the
packaging job rather than to this host. Getting there took two fixes in the harness itself, committed as
`0c14832`:

- The `migration` gate could not run *from the harness at all*. `release-gates.sh` invokes every gate
  with no arguments and lets each find its own input, but `migration-test.sh` takes
  `OLD-DEBS NEW-DEBS [WORKDIR]`, so with `RUNNER`, `MORI_OLD_DEBS` and `MORI_NEW_DEBS` all supplied it
  died on its own usage line: `migration-test.sh: line 47: 1: usage: …`. The gate that measures the
  upgrade path was reachable only by hand. It now receives the two named archives and a work directory
  under the run's own log directory — exported as `MIG_WORK`, so the runner mounts *these* archives
  rather than the previous run's. `upgrade-same-names.sh` also counted its assertions into a 0/1 flag,
  so a sixteen-assertion upgrade was reported by the harness as `ok exit 0` with no number beside it; it
  prints `16 passed, 0 failed` now.
- The closing paragraph was wrong in the opposite direction. It counted every skipped gate, and the
  `install` gate is skipped on every host by design, so *"--release refused"* printed on a complete
  release run — and the script still exited 0. A warning that fires always is a warning nobody reads,
  and a verdict that contradicts its own exit code is the exact failure mode this file exists to
  prevent. It now counts only gates that could have run here, names them, and exits 1.

With those in place the migration gate ran on the published bytes themselves: the same 1.3 seed, the same
16 assertions, 27 packages unpacked and configured, `unchanged across the upgrade: none`, and the seeded
packages afterwards reading `1.4.0~rc1+git20261230103809.7074b84+ci20261230104113`.

**Published.** `publish-archive.sh --dry-run` first — *"signed and verified by key 4C3F3EC1E23C384F
(valid until 2027-12-27T12:00:00Z)"*, *"34 packages across 1 index(es), all present and hashing to what
the signed index records"*, *"dry run: would force-publish one commit of 319 files"* — and then the same
command without `--dry-run`: the `archive` branch moved from
`0818c80ec1236124d204af8463c3286d1da3428d` to `9e054d930018e7839a01ae5a7ab22ff603773656`. That refspec is
the only force-push in the whole pipeline, it names the generated `archive` branch on both sides, and
`main` and every source branch are unreachable from it. `morios-1.2.0` and `morios-1.3.0` — their tags,
releases and published trees — were not touched, and `0818c80e…` is recorded as the rollback head.

**What the served bytes answer.** `archive-live-check.sh`: **19 passed, 0 failed**, over HTTPS, with no
credential anywhere in the request. The served `InRelease` is a clearsigned message that `gpg` verifies
against the keyring the image installs; the signature is from the subkey that keyring names; all six
files the `Release` binds are served and hash to what the signature covers; 34 entries in `binary-amd64`,
no other architecture offered, `binary-arm64` a 404; all 34 packages downloadable and hashing to what the
signed index records; `apt-get update` succeeding against the live archive using only the shipped
keyring; and `mori-update check` accepting it — `channel: nightly`, a status that is none of `error`,
`blocked` or `no-archive`, *"the updater accepted the index because
7C0B8F5FF26DC3C84C3CC6294C3F3EC1E23C384F signed it"*. The served index reads `Mori-Version: 1.4.0~rc1`,
and the candidates it names for `mori-release`, `mori-update` and `mori-archive-keyring` carry the stamp
above. A machine already on Mori therefore reaches 1.4.0~rc1 with `apt-get dist-upgrade`, which is the
thing the migration gate measured first and the updater then checked second.

**Checksums, tag and release page.** `morios-1.4.0-rc1-SHA256SUMS.txt` lists every file the published
tree serves — 130 lines: 7 of header, 9 `dists/` entries, 114 pool files (34 `.deb`, 28 `.dsc`, 52
source tarballs) — rooted at the archive URL and naming the commit published (`9e054d93…`) and the head
it replaced (`0818c80e…`). Twelve entries chosen across `dists/`, amd64, all and source were re-fetched
from the served tree and verified with `sha256sum -c`: all OK. The tag `morios-1.4.0-rc1` points at the
merged `main` of `mori-os`; it is **annotated and unsigned**, because signing tags would require a
git-signing key this project has never had — `morios-1.2.0` and `morios-1.3.0` are lightweight tags —
and the artifact this release asks people to trust is the APT-signed index, whose signature the checks
above verify. The GitHub release `https://github.com/Morii-OS/mori-os/releases/tag/morios-1.4.0-rc1` is
marked a **prerelease**, carries this document as its body and the checksum file as its only asset, and
**publishes no ISO**: 1.4 is an update to an installed system, and the only image Mori publishes is the
installer that carries it.

## Known limitations

- **This is a candidate, and the missing validation is the physical kind.** Everything below was
  measured in CI, in a disposable Debian 13 guest under QEMU/TCG (no KVM, no GPU paths, no host
  device passthrough), or against the published bytes. No AMD hardware was tested beyond building for
  amd64, and the developer's own machine was never touched. Acceptance on real hardware is the
  developer's decision, and until it happens 1.4 is `1.4.0~rc1`, not `1.4.0`.
- **No ISO was built for 1.4.** It is an update to an installed system, and the only image Mori
  publishes is the installer that carries it; making a candidate image would put an unvalidated
  download in front of people who cannot tell it from a release.
- **Signing happens on an engineering host, not in CI** — the same reason 1.3.0 gives. The repository
  carries no secret, and moving a private archive key into one to make a job green is an owner's
  decision. So the `Repository` job fails at its Index step with *"no APT_SIGNING_KEY, and an unsigned
  archive is not something a Mori system can install from, so it is not published"*, and `Publish` is
  skipped behind it, on every automatic run. The `Install` job no longer waits on that: it indexes
  what its own run built into a scratch tree (`debian/ci/scratch-repository.sh`) and installs that,
  and against an unsigned tree `install-check.sh` asserts the installed `mori-update` refuses it.
- **A `prerelease` channel exists in the updater but cannot be served yet.** `CHANNELS` maps
  `stable → trixie-stable`, `prerelease → trixie-prerelease`, `nightly → trixie-nightly`, but the
  shipped `mori-archive-keyring` conffile authorises only `trixie-nightly`. Publishing another suite
  needs a keyring change, and a keyring change can only reach a machine through the archive — so the
  extra channels are correct code with no bytes behind them, and switching channels is deliberately
  not implemented in Settings.
- **Builds are not bit-for-bit reproducible**, and the version string embeds the CI build stamp. That
  means an update moves packages whose source did not change, exactly as 1.3.0's did, and "what
  changed" is easier to read from `docs/REGRESSION-COVERAGE-1.4.md` than from `apt`.
- **1.4's new strings are not translatable yet.** `po/cutefish-settings.pot` was last regenerated on
  2026-12-20 and holds 667 msgids; the menu bar page, the Control Center rows, the text-weight and
  pointer-tone controls and the updater's refusal reasons appear in none of the 23 `.po` files, and in
  the template either. A non-English desktop shows English for all of it until the template is
  refreshed and translators run.
- **`mori-framework` has no test harness.** Its three 1.4 commits — wallpaper concepts, pointer-tone
  ownership, session text weight — are proven by the suites of the projects that consume them
  (compositor, settings, core) and by the CI build, not by tests that live in that repository.
- **The wallpaper credit problem is unresolved and is not made worse.** The 10 concepts 1.4 ships are
  Mori-drawn; separately, the 12 upstream files under `mori-wallpapers/sources/` carry no EXIF at all,
  which `docs/LICENCES.md` already calls the open blocker. 1.4 neither adds to it nor fixes it.
- **Two shell icons still embed bitmaps.** `mori-compositor/data/shell/application-missing.svg`
  (8,374 B) and `data/shell/launchpad.svg` (16,830 B) are pre-existing raster-in-SVG artwork outside
  the identity set; the Bloom work deliberately did not reach them, so they are the last surfaces
  where "drawn, not photographed" is not yet true.
- **The Alt-Tab island keeps its own radii.** `src/switcher/switcher_view.h` holds 36 and 22 while
  every other floating surface moved onto `ui::Theme`'s scale. That is a recorded exception, not
  drift the token guard missed — the guard's job is to fail when a surface invents a radius silently,
  and this one says so in the source.
- **Two limitations 1.3.0 recorded and 1.4 did not remove.** The bar's measurements in
  `menubar_metrics.h` remain a documented reading of what 1.2.0 shipped with every judgement marked
  *Assumption*, because Mori still has no design sheet for the bar; and the dock's length along its
  row still follows its contents, so thickness, radius, margins and the reserved work area are
  independent settings while length is not.
- **The `migration` gate asks a different question of 1.4 than it did of 1.3, and says which one it
  asked.** Its first half was `rename-parity.sh`: the file lists of a package built under its old name
  beside the same package built under its new name, *from the same sources*, because that is how a
  rename that silently installs nothing is caught. 1.4 has no such pair. The rename landed in 1.3, so
  in the only pre-1.4 archive there is, the five `cutefish-*` names are already the `oldlibs` stand-ins
  — six entries each, directories and documentation, zero payload files — while 1.4 ships their
  payload. Compared that way the gate failed with nothing removed and 2464 files added in the icon
  theme (the pointer-tone cursor set and the `Mori` and `Mori-dark` themes), 47 in the wallpapers (the
  Bloom pairs), 13 in the Qt plugins, 6 in the desktop meta-package and 2 in the release package. That
  was the test reading `rename-pairs.txt` — the history of the migration — as though it were this
  release's diff. `migration-test.sh` now decides from the archives it is given: a pair counts only
  where the old name still carries files, and with nothing pending it runs
  `debian/ci/upgrade-same-names.sh` — the same-name upgrade measured above — instead, refusing to
  report anything at all when the seed and target version it needs are not named. Rename parity is
  still not a question 1.4 can answer; what changed is that the gate says so and measures the thing
  this release can actually break.
- **The published archive answers "what is available" from a signed index that names one release at a
  time.** `trixie-nightly` now names `1.4.0~rc1`, so an installed machine reads that; the suite keeps its
  history in the pool, so a machine that has not upgraded is not stranded by the move. That is the
  intended behaviour of an index, and it is why publishing — not building — is the step that changes what
  a machine believes it is running.
- **The `live-archive` gate races with a publish, and a red run there can mean nothing is wrong with the
  tree.** That gate checks the bytes a client actually receives, while publishing force-replaces the
  branch it is downloading from. One attempt at `0c14832` went red on nine pool files that moved
  mid-check, one minute after the publish. The gate did its job; the ordering is what a reader needs to
  know, and the retry is **52743796111**.
- **`mori-packaging` head at publish time was one commit ahead of the head the published artifacts were
  built from.** The published bytes are from **52732683151** at `7074b84`; `0c14832` changes only
  `debian/ci/release-gates.sh` and `debian/ci/upgrade-same-names.sh`, which reach no package, so the next
  build's version strings move with them and nothing else does.
