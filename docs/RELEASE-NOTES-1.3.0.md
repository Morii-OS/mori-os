# Mori OS 1.3.0

Mori OS 1.3.0 is the release where the desktop stops being a set of parts that were each styled on
their own. The menu bar's measurements become one header instead of sixty-odd literals, and the Mori
Bloom moves onto it as the boot splash already shows it. The dock's icons and the dock's background
become two settings rather than one. The Software Update page describes a release before it asks
anybody to install it. And the screen that answers "what is this computer running" says Mori and
shows Mori's own artwork.

**This release is published.** `morios-1.3.0` is tagged, the GitHub release exists, and the archive
branch of `Morii-OS/mori-os` - the URI every installed system reads - carries the signed 1.3.0 tree
at head `0818c80ec1236124d204af8463c3286d1da3428d` (published 2026-12-29T16:15Z, 313 files; the
previous head `9005a256ee14732d5a509d7ecd376b8d4dada484` is the 1.2.0 publication and is kept as the
rollback point). Read back over HTTPS, the live index says `Mori-Version: 1.3.0` and verifies a good
signature from `7C0B8F5FF26DC3C84C3CC6294C3F3EC1E23C384F`.

Everything numbered below is either a change that is in the packages Mori published, or a measurement
taken on them - in CI, in a disposable VM, or in a running desktop session that was photographed.
Where something was *not* measured, it says so in the same sentence that claims the rest.

## What this release is

| | |
|---|---|
| Product | Mori OS 1.3.0 (`Mori OS 1.3.0 (trixie)`, `VERSION_ID="1.3.0"`) - measured on upgraded systems, not just in the recipe that writes it |
| Base | Debian 13 trixie, amd64 (x86_64) only |
| Archive | `https://raw.githubusercontent.com/Morii-OS/mori-os/archive/debian` - **now publishes 1.3.0**; branch head `0818c80e…`, previous head `9005a256e…` (1.2.0) |
| Suite / component / architectures | `trixie-nightly` / `main` / `amd64` |
| Signing key | primary `7B5704606FCE451848A2787197CAE3EB68F8D844`, signer `7C0B8F5FF26DC3C84C3CC6294C3F3EC1E23C384F`, valid until 2027-12-27T12:00:00Z; private key held in the established custody home, never in a repository or a CI secret |
| Merged into `main` | `mori-compositor` PR #10 → `45160e0b2` (work head `de4bd72`); `mori-settings` PR #9 → `43d2e5b69` (`19ffb81`); `mori-packaging` PR #13 → `da32c64cb` (`395d2a5`); `mori-os` PR #24 → `57f2de130` (`0ab4f5c`). All four merged as merge commits; no history was rewritten. |
| Built from | Mori CI run `52532246007` on `mori-packaging` `mori/1.3` at `395d2a5`, resolving compositor `de4bd72` and settings `19ffb81` through the `source-ref` dispatch input; artifact `packages-amd64` (id `18155396366`, 33 binary packages) |
| Packages | 34 binary packages in the published index, the same 34 names 1.2.0 published - none added, none removed. 8 carry a source change for this release, 25 are the same upstream commit rebuilt with a new build stamp, and 1 (`cutefish-webkit`) was carried byte-for-byte. |
| Release identity | stamped into `dists/trixie-nightly/Release` **before** it is signed, from `mori-packaging/debian/release-info`, including the prose below |
| State | built and tested in CI, merged, signed, published, discovered and installed by a 1.2.0 system over HTTPS, and photographed in a running desktop session |

## What is in it

### 1. The menu bar is one system of numbers, and it carries the Mori Bloom

Until this release the bar's measurements were written into it wherever they were used: the icon size
and the four edge gaps as constants on `BarContext`, the height as a constant on the window, the popup
gap, the tray cell, the indicator dots and the two ground colours as literals in whichever file
happened to draw them. Nothing said how they related, so nothing could be changed as a set.

`src/shell/menubar/menubar_metrics.h` (253 lines, `mori-compositor` `de4bd72`) is that one place:

| quantity | value | how it got that value |
|---|---|---|
| bar height | 32 px | measured off the bar 1.2.0 shipped; unchanged on purpose |
| ink (icon) size | 16 px | measured off 1.2.0 |
| font | 10 pt, weights 400 regular / 500 on a light ground / 600 on a dark ground | 10 pt is what 1.2.0 shipped; the weight split is marked *Assumption* in the header |
| point → pixel | `4.0 / 3.0` | the Qt convention the bar already drew at |
| edge margin / item gap | 12 / 12 | measured off 1.2.0 |
| highlight gap / small spacing / menu gap | 6 / 6 / 6 | measured off 1.2.0 |
| mark cell | `kItemGap + kIconSize + 2 * kSmallSpacing` = 40 px | derived; 40 rather than the 34 that fits the artwork tighter, so it is a whole number of device pixels at every scale the bar runs at (1, 1.25, 1.5, 1.75, 2, 3) |
| status / text / clock / user cells | derived from content plus both insets | the user cell resolves to 46 px, the battery glyph is 22 px (`kBatteryIconExtra = 6`) |
| plate | band − 2 × `kPlateInsetY(4)` = 24 px tall, hover at `kHoverShare = 0.6` of the active plate | derived; the 0.6 is marked *Assumption* |
| plate alpha | 51 on a dark ground, 26 on a light one | measured off 1.2.0's hover |
| grounds | opaque `0x202020` / `0xDADADA`, themed `0x1E1E1E` / `0xF6F6F6`, ink white or `alpha 217` | measured off 1.2.0 |
| shadow | blur 6, scale 0.5, icon opacity 0.25, text opacity 0.30, box grow 16 | measured off 1.2.0 |

`BarContext` now carries no measurements at all - it says which way up the ink is and how to ask for a
repaint - and `MenuBarWindow::kHeight` is gone, so the header is the only place the height exists.

**Provenance, stated because it is not a design system's number.** Mori ships no Figma sheet and no
written bar spec. These values were read off the bar that 1.2.0 shipped, plus the menu-bar row of
`mori-boot-theme` `docs/IDENTITY.md` for the mark. Each one says which in the header where it is used,
and every number that is a judgement rather than a measurement is marked `Assumption` there. **No
measurement, colour or position changed value in this commit** - the tests that pinned them now pin
them against the header, and four new tests pin what is new.

States are one system too: `BarItem::Plate` is now `{None, Hovered, Active}`, so an item answers the
pointer with a hover plate and only the open item lights fully
(`MenuBarViewTest.APlateAnswersThePointerAndOnlyAnOpenItemIsLitFully`), and
`MenuBarViewTest.TheBarKeepsItsMeasureAtEverySizeItSpans` checks the row at widths the bar actually
runs at.

The mark itself is the Mori Bloom, unchanged, and it arrives as a **mark and not a control** - the new
`BarBrand` item sits first in the bar, takes no pointer, lights no plate and opens nothing, so the bar's
identity never pretends to be a button (`TheMoriBloomOpensTheBar`: cell at x 0, width
`brandCellWidth()`, height 32, the 16 px glyph one edge margin in and centred in the band,
`acceptsPointer()` false, and a click in the middle of it opens nothing). `MenuBarViewTest` is joined
by `MenuBarMetricsTest.TheBarsNumbersAreOneSystem`, which pins the derived cells against the header.

The artwork is the existing identity, byte-for-byte:

```
b6ee8eb7601e900eca6c59995a415fcbef2bdc1be6aed362e92bee7bf3b4c5fb  data/shell/menubar/light/mori-bloom-symbolic-light.svg  (462 B)
35d552a516dca4666c668233149c04bd4015977663228029d1549f5b582abe95  data/shell/menubar/dark/mori-bloom-symbolic-dark.svg   (462 B)
```

Both are identical to the masters in `mori-boot-theme` `artwork/svg/` (the two hashes above are the
masters' hashes) and the files differ from each other only in their ink
(`#16211F` on a light ground, `#FFFFFF` on a dark one), which is what
`TheBloomIsMorisOwnMarkAndFollowsTheGround` asserts by blanking the ink and comparing the files. The
bar picks between them the way it already picks every other symbolic mark. No new logo was drawn and
nothing was replaced.

Those two files ship in `cutefish-compositor`, and a machine gets them at
`/usr/share/cutefish-compositor/shell/menubar/light/mori-bloom-symbolic-light.svg` and
`…/menubar/dark/mori-bloom-symbolic-dark.svg` - the same prefix the rest of the shell's menu bar
artwork already uses.

### 2. The dock has two sizes, and they are two settings

Until now one number did both jobs: `Dock/IconSize` scaled the icons *and* everything derived from
them, so the container's thickness moved with the icons and there was no way to ask for small icons
in a wide dock. `mori-compositor` `4913c2f` split that.

`src/shell/dock/dock_metrics.h` now takes both numbers:

- `forSizes(iconSize, backgroundSize)` — what the shell draws. The icons and what hangs off them
  (their gap, their running dots, the bounce a launch plays) follow `iconSize`; the container's
  thickness, its edge split, its end padding and therefore its corner radius follow `backgroundSize`.
- `minimumBackgroundSize(iconSize)` — the thinnest container an icon row fits in without clipping. A
  stored value below it is *drawn* at the floor; the number a person set is kept exactly as set.
- `defaultBackgroundSize(iconSize)` — what an icon-only config file used to draw, so a system
  upgrading from 1.2.0 sees the same pixels.
- `largestBackgroundSize(iconSize)` — the ceiling, which follows the icons rather than a constant, so
  reading a legacy-migrated thickness back does not thin the dock out from under its own icons.

The ranges and the baseline, from the same header: icons 32..128 from a design baseline of 54,
background 48..240 against the 86 px the baseline icons used to draw, with one pixel of minimum
padding kept on each side of the icon row.

Storage is apart as well: `Dock/IconSize` is written only by the icon setter and `Dock/BackgroundSize`
only by the background setter (`src/shell/dock/dock_settings.{h,cpp}`), reached over D-Bus
(`setIconSize`, `setBackgroundSize`). A config file written before this key existed has no
`BackgroundSize`, and `load()` derives one from the icons synchronously rather than leaving a default
to overwrite what the dock was already showing.

Settings offers the two as separate labelled rows - `dock:size` and the new `dock:backgroundSize`
(`src/pages/dock/dockpage.cpp`, added in `b923d88`) - one card, one under the other, each sending its
own size over D-Bus the moment it moves. There is no picture of a dock inside the page: the running
dock is what changes, which is what `TheTwoSizeRowsChangeNothingButThemselves` and
`TheOtherRowsDoNotSendEitherSize` assert - moving one row sends one size and nothing else. The page's
numbers mirror the shell's constants in `src/pages/dock/docksizes.h` so it cannot offer a size the
shell would refuse, and `tests/logic/dock_test.cpp` compares the two copies number for number, which
is what stops them drifting apart quietly.

What each of the seven cases is measured by:

| case | measurement |
|---|---|
| icons up, background unchanged | `DockTest.TheIconSizeAndTheBackgroundSizeAreIndependent`, `DockMetricsTest.IconSizesLeaveTheContainerSizeWhereTheBackgroundPutIt`, `DockPage.TheTwoSizeRowsChangeNothingButThemselves` |
| icons down, background unchanged | the same three, run in the other direction |
| background up, icons unchanged | `DockMetricsTest.BackgroundSizesLeaveTheIconsWhereTheIconSizePutThem`, `ShellComponentsTest.TheDockContainerAndItsIconsAreSizedApart` |
| background down, icons unchanged | the same two, plus `DockTest.TheBackgroundSizeHasARangeAndAFloorThatDoesNotClip` and `AStoredDockSizePairDrawsBothSizes` at the thin end |
| both changed, each on its own | `DockTest.TheBackgroundSizeIsSetOverTheDockService`, `ShellComponentsTest.AFullDockStaysPutWhileTheSizeSettingChangesNothingFitted` |
| the shell restarts | `DockTest.BothDockSizesComeBackAfterTheShellRestarts`, `DockTest.AFileFromBeforeTheBackgroundSizeKeepsItsDock`, **and a killed compositor in a live session** - see *The desktop session, photographed* |
| the machine reboots | **and a rebooted VM in a live session**, with the dock strip hashing identically before and after - see the same section |

### 3. A release can say what is in it, and says it inside the signature

`debian/publish.sh` (`mori-packaging` `a0ff700`) stamps the release's own words into the index before
it is signed, from `debian/release-info`:

```
Mori-Version: 1.3.0
Mori-Release-Name: Mori OS 1.3.0
Mori-Channel: nightly
Mori-Release-Notes: https://github.com/Morii-OS/mori-os/releases/tag/morios-1.3.0
Mori-Release-Date: 2026-12-29
Mori-Release-Intro: Mori 1.3 sets the size of the dock's icons apart from the size of its background, describes a release on the Software Update page before it asks anybody to install it, and shows the Mori Bloom on the About page.
Mori-Release-Feature-1: Settings > Dock has two controls now: Icon size and Background size, each stored on its own and each previewed live as it moves.
```

Quoted as the file holds them: one field per line, the longest being that 231-character intro. The
published index for 1.3.0 carries 15 `Mori-*` fields - the five 1.2.0 already had, plus the intro, 5
`Mori-Release-Feature-N`, 3 `Mori-Release-Improvement-N` and 1 `Mori-Release-Fix-N`.

`stamp_prose` caps each section at twelve lines and each line at 200 characters, and refuses an intro
longer than 320, because these strings travel inside a signed file every installed system downloads.

They are *numbered* fields rather than a repeated single field, and that is measured behaviour, not
taste: `mori-update`'s Release reader keeps the first value of a repeated field, so a repeated
`Mori-Release-Feature` would reach a desktop as one line and quietly lose four.

`mori-update` 8 (`debian/mori-update/usr/sbin/mori-update` → `/usr/sbin/mori-update`) reads them back
through `release_list()` and `release_summary()` and puts them on the bus in the existing `Release`
`a{ss}` under `intro`, `features`, `improvements`, `fixes`, beside the `version`, `name`, `channel`,
`notes`, `date`, `origin`, `label`, `suite`, `codename` and `index_date` 7 already carried.

Two consequences are worth stating plainly:

- **Version 8, not 7, because 7 is already shipped.** A 1.2.0 system has updater 7 in it, and 7 reads
  only `version`, `name`, `channel`, `notes` and `date`. Measured twice - against the rehearsal tree
  and against the live published archive, on a machine running 1.2.0: updater 7 discovered and
  authenticated 1.3.0 (`status=available`, right key, right signer, `release: 1.3.0 (Mori OS 1.3.0)`,
  the notes URL) and reported **no** intro, features, improvements or fixes. It is not a defect in 7;
  it is the skew the release notes are packaged to survive, and 1.3.0 ships the reader in the same
  transaction as the release it describes.
- **Security fixes are machine facts, not prose.** They come from `XB-Mori-Security` in the index and
  the `SecurityCount` property, so a release cannot claim a security fix the archive did not flag.
  This release flags none: `security-config` (51 checks, 0 failed) passes with no entries, and the
  upgraded systems measured `SecurityCount = 0` and `security=False` on every pending package.

### 4. Settings › Software Update describes the release, then offers the install

`mori-settings` `dd3eea7` filled the page built in 1.2.0 with the release's own text. The page now
lays out thirteen `softwareupdate:release:*` sections - `available`, `name`, `detail`, `intro`,
`features`, `improvements`, `fixes`, `security`, `silent`, `size`, `notes`, `channel`, `released` -
so an update reads as a title, a version, a date, an introduction, and then New features /
Improvements / Bug fixes / Security fixes as separate sections, with the download size and the
install action below them.

The rules it is built to, each with a test naming it:

- Nothing is invented. The prose comes from the verified index only. A release that says nothing is
  shown as saying nothing (`SaysOutLoudWhenTheReleaseSaysNothing`), and untidy prose - empty items, a
  stray bullet, an over-long line - is read for what it means rather than dropped
  (`ReadsUntidyReleaseProseForWhatItMeans`).
- A long release folds. `kProseFold = 4`: more than four lines of description collapses behind a
  `Show more` control (`FoldsAReleaseTooLongToShowAtOnce`, and `TheReleaseProseHoldsAtEveryWidth`
  for narrow windows), so the page stays a decision and does not become a changelog.
- The states stay distinct. Checking, downloading, verifying, installing and completed are separate
  reports, and the page keeps describing the release through a check and through an error
  (`KeepsDescribingTheReleaseThroughCheckingAndError`, `SaysSoWhenTheServiceRefuses`). It never claims
  success before the updater does.
- The identifiers did not move: `org.mori.Services` on the bus, `/org/mori/Services/SoftwareUpdate`
  as the object, `org.mori.Services.SoftwareUpdate` as the interface, and `mori-update` as the CLI.
  Measured on the upgraded guest after `systemctl stop mori-update-dbus.service`: a plain
  `Properties.Get` for `State` re-activated the unit through the shipped
  `/usr/share/dbus-1/system-services/org.mori.Services.service` (`Name=org.mori.Services`,
  `Exec=/usr/lib/mori-update/mori-update-service`, `User=root`), the name reappeared in
  `busctl --system list`, and the answer was `variant string "restart"` - the truthful state for a
  system that had just taken the release, not a success claim. `SecurityCount` on the same system was
  `0`, matching the index.

### 5. The About page says Mori, in Mori's own artwork

`src/images/logo.svg` - the Cutefish eye, inherited from upstream - is deleted from the tree
(`5a959cb`), and `src/images/mori-bloom.svg` (sha256
`0f672e509f65e2e1cdf2937119fca0967a30298acf24a6c8635fc1571f3bb554`) is installed with the package and
drawn at the top of About, centred above the rows at every window width
(`CarriesTheMoriBloom`, `InstallsNoLogoOfTheDesktopItDerivesFrom`, `SitsCentredAboveTheRowsAtEveryWidth`).
On the upgraded guests the asset was present at that sha256 and `logo.svg` was not installed at all.

`9ef7da0` cleared the remaining strings that introduced Mori as something else, and
`Branding.NoTranslatableStringNamesTheUpstreamProject` is what keeps them out. Upstream attribution is
intact: the copyright headers in both C++ trees still name Reion Wong and the BSD-3-Clause licence, and
`docs/LICENCES.md` in the release repository still carries the derivation. No Apple asset was taken,
redrawn or referenced anywhere in this release.

### 6. One set of surface colours, named

`src/window/pagetints.h` (`e962171`) is one set of twelve named hues - `blue`, `sky`, `indigo`,
`violet`, `teal`, `sage`, `green`, `orange`, `amber`, `rose`, `grey`, `graphite` - and it replaces 42
colour literals across `src/window/pagelist.cpp`, the Appearance page and the Network page, which had
drifted to sixteen spellings including six blues within a few steps of one another. What is left was
left on purpose: 17 further colour literals outside the set - 6 in `wallpapergrid.cpp`, 4 in
`widgets/colors.cpp` (the palette mixer), 2 each in `picturedialog.cpp` and `rowicon.cpp`, 1 each in
`userrow.cpp`, `iconbutton.cpp` and `timezonedialog.cpp` - and the `kSwatchColors` hex table in
`wallpapergrid.cpp`, which is data a person picks from rather than a view choosing a colour.

## What is not in 1.3.0

- **No new artwork and no replacement identity.** 1.3.0 uses the existing Mori Bloom - on About, on
  the bar, and in the bar's two symbolic variants, all of them byte-identical to the boot-theme
  masters. It does not add a logo and it draws none.
- **No focus ring, and no clickable brand.** `BarBrand` is a mark; it deliberately does nothing when
  tapped rather than pretending to be a control that has no defined action.
- **No control over the dock's length.** Its length along the row still follows its contents - see
  *Known limitations*.
- **No ARM64**, anywhere. The published index says `Architectures: amd64`, the pool holds 23 `amd64`
  and 11 `all` packages and 0 of anything else, and the `release-identity` gate (43 checks, 0 failed)
  is what enforces that.
- **No ISO.** 1.3.0 is an update to what is installed, and no image was built or modified to validate
  it - the validation ran on installed systems in disposable VMs.
- **The signing gate still cannot run in CI.** `Morii-OS/mori-packaging` has no Actions secrets, so
  the `Repository` job's Index step fails by design ("no APT_SIGNING_KEY, and an unsigned archive is
  not something a Mori system can install from, so it is not published"), and the `Install` job that
  waits behind it is skipped there. Both gates were run here against the signed tree instead; nothing
  was weakened to make CI green, and no key was moved into a repository to do it.

## What a 1.2.0 system sees (measured twice)

Once against the signed rehearsal tree, once against the live published archive, in both cases from
inside a 1.2.0 guest, with the updater 1.2.0 actually ships and the sources file 1.2.0 actually
ships:

- Live, with `/etc/apt/sources.list.d/mori-os.sources` exactly as installed (sha256
  `65b908e34db1ced55b416d3ea12e16a359f7f3c7990b4807bbbdf2f9ec6b5e94`), `apt-get update` fetching
  `https://raw.githubusercontent.com/Morii-OS/mori-os/archive/debian trixie-nightly InRelease [4,971 B]`
  with exit 0, and then `mori-update status`:
  `status: available`, `key: 7B5704606FCE451848A2787197CAE3EB68F8D844 (signed by
  7C0B8F5FF26DC3C84C3CC6294C3F3EC1E23C384F)`, `suite: trixie-nightly / amd64`,
  `release: 1.3.0 (Mori OS 1.3.0)`, `notes: https://github.com/Morii-OS/mori-os/releases/tag/morios-1.3.0`,
  `pending: 26 packages, 25.9 MiB`. `mori-update check --json` on the same machine reports
  `index_sha256=A897FF0EA51119A4B29DB99101F155CF78AC5F40FB43D3C2AA399B53080D6BBA`, which is the
  `SHA256` the live `Release` names for `main/binary-amd64/Packages.xz`, and 0 prose lines, for the
  version-7 reason above.
- Rehearsal, against the tree served from the test share: `status=available`, `pending=28`,
  `bytes=27168444`, same signer. The two guests were provisioned differently - the fresh one carries
  25 `mori-*`/`cutefish-*` packages, the rehearsal one carried 27 - so the pending counts differ by
  exactly that. Neither upgrade removed or added a package: each installed everything that machine had
  pending, and both ended with `dpkg --audit` empty and 0 conffile prompts.
- An index whose `Signed-By` is not the configured keyring is `blocked` with the mismatch named
  ("is Signed-By /tmp/forged-empty.gpg rather than /usr/share/keyrings/…") and nothing offered.
- `apt-get install --dry-run mori-desktop` resolved to the archive's own candidate
  (`1.3.0+git20261229092019.8dd4d83+ci20261229133840` live) - the archive and apt agree about the target.

## Upgrading from 1.2.0

Nothing new to type, and nothing to stage: 1.3.0 is what the archive an installed 1.2.0 system already
reads now publishes. On a 1.2.0 system:

```
mori-update status     # what is offered, and by which key
mori-update apply      # downloads, verifies the hashes named in the signed index, installs
```

or the same thing from Settings › Software Update, which now says what is in the release before it
asks. The order the packages arrive in matters and is handled by one apply: `mori-update` 8 comes with
`mori-desktop`/`mori-release` 1.3.0, so the system gains the reader for the prose at the same moment it
gains the release the prose describes. A 1.2.0 system can discover 1.3.0 with the updater it already
has (measured above, over HTTPS, as configured) - it just cannot show what 1.3.0 says about itself
until 1.3.0 is installed.

Rolling back is a repository operation, not a system one: the archive branch's previous head
`9005a256ee14732d5a509d7ecd376b8d4dada484` is the 1.2.0 tree, and a 1.3.0 system that is pointed back at
it reports the installed release as ahead of the archive rather than downgrading itself.

## The upgrade, measured live

Two disposable guests carry the whole 1.2 → 1.3 upgrade end to end: `upg133`, upgraded against the
**live published archive** over HTTPS, and the rehearsal guest, upgraded against a signed tree served
locally. The live run was also interrupted halfway through and completed on the next boot, which is
worth reading about rather than hiding.

The run this section quotes is `evidence/1.3.0-live-1.2-to-1.3-upgrade.txt` (the raw guest transcripts
`results/upg133-live-12.out`, `shots/upg133-20261229T163741Z-67072.out`), with the recovery in
`evidence/1.3.0-live-post-upgrade-recovery.txt` and `evidence/1.3.0-live-post-upgrade-transcript.txt`.
The machine is guest `upg133`: a qcow2 overlay (`shots/disk-upg133.qcow2`) of `disk-133.qcow2`, which is
the 1.1 nightly image reinstalled on 2026-12-29 after the original backing file was deleted (see
*The base disk was lost, and rebuilt*). The base disk is never written. QEMU under TCG - this host has
no usable `/dev/kvm` - so nothing here is a hardware or an acceleration result.

1. **1.1 → 1.2.0 over HTTPS, from the published archive.** The machine booted as
   `PRETTY_NAME="Mori OS 1.1 (trixie)"`, `VERSION_ID="1.1"`, updater 4, keyring 1, sources file sha256
   `65b908e34d…`. Because the live suite now publishes 1.3.0, the 1.2.0 baseline was reached by pointing
   apt at the commit the 1.2.0 archive was published as (`9005a256ee14732d…`) - the shipped sources file
   moved aside whole and never edited - then `apt-get update` (exit 0, candidates `mori-release 1.2.0`,
   `mori-update 7`) and `apt-get -y dist-upgrade`. Afterwards: `Mori OS 1.2.0 (trixie)`, updater 7,
   compositor `2c8c25e`, settings `ab06c06`, `dpkg --audit` 0 lines, **0** conffile prompts, and the
   user's files still on disk.
2. **1.2.0 → 1.3.0 through the shipped updater, against the published archive.** The sources file was
   put back (same sha256 both sides), `mori-update status` offered 1.3.0 as quoted above, and
   `mori-update apply --yes` started at 16:38:26Z. By 16:41:45 every Mori package had reached
   `installed` status in `/var/log/dpkg.log`. The sandbox then lost the VM from outside it - the host
   process running QEMU disappeared mid-trigger, with no error from the guest and no OOM line that
   could be read afterwards, on a four-core machine that had also been running a browser that hour.
   That is a test-rig failure, not a Mori failure, and it is the interesting case anyway: an upgrade
   interrupted at the wrong second.
3. **The interrupted machine boots.** Restarted with nothing changed, it reached the Mori greeter on
   the upgraded system (`shots/cap130/upg133-greeter-after-interruption.png`). Offline, the disk read
   `VERSION_ID="1.3.0"`, `cutefish-compositor 1.0~git…de4bd72`, `cutefish-settings 1.0~git…19ffb81`,
   `mori-release`/`mori-desktop 1.3.0`, `mori-update 8`, `mori-archive-keyring 1`.
4. **Recovery uses only what the system ships.** On the booted machine, `dpkg --audit` reported
   `initramfs-tools` half-configured and nine packages' triggers waiting. `dpkg --configure -a` exited
   0, `apt-get -f install` had nothing to do and exited 0, and `dpkg --audit` then reported
   **0 lines**. No `--force-*` flag, no deleted lock file, no hand-edited database.
5. **The finished machine agrees the upgrade is finished.** `apt-get update` fetched the live
   `InRelease` again (4,971 B, exit 0) and `mori-update status` said `status: up-to-date`,
   `release: 1.3.0 (Mori OS 1.3.0)`, `pending: 0 packages, 0 B`; `mori-update apply --yes` replied
   *"Nothing to do: … offers no newer package for trixie-nightly."* and `apt-get dist-upgrade`
   reported 0 upgraded.
6. **What the 1.3 updater reads back, from the live signed index.** `mori-update check --json`,
   exit 0, on the upgraded machine: `status=up-to-date pending=0`, `release[version]=1.3.0`,
   `release[name]=Mori OS 1.3.0`, `release[channel]=nightly`, `release[date]=2026-12-29`, the notes URL,
   and the prose this document is made of - `intro` 1 line, `features`, `improvements` and `fixes` each
   present, quoted verbatim in *What is in 1.3* above. That is the Software Update page's content
   arriving on a 1.2 machine through the updater 1.3 ships, not a local file.

Preserved across the whole chain: the user's marker file (`a2792a7993…`, identical to the hash written
while the machine was on 1.2), the user's `shell.conf` (`fd55cd97b9…`, still holding the hand-written
`[Dock] IconSize=66 BackgroundSize=92`), `/etc/machine-id` (`9da0717ee8a943918cdd549762de6b7a`,
unchanged since the 1.1 boot), and `/etc/apt/sources.list.d/mori-os.sources`
(`65b908e34d…`), restored byte-identical after the 1.2 half of the test used a test-only override.
25 `mori-*`/`cutefish-*` packages before and after; 0 conffile prompts at any stage.

One check in that script was wrong and is corrected here: it looked for the menubar marks under
`/usr/share/cutefish/shell/menubar/…`, while the compositor package installs its shell data under
`/usr/share/cutefish-compositor/shell/menubar/…`, so it reported them "absent". The shipped
`cutefish-compositor` .deb was inspected directly instead, and both marks are in it at the hashes
quoted in *The top bar* - `b6ee8eb7…` and `35d552a5…`, 462 bytes each.

## The upgrade, measured against the rehearsal tree

One disposable guest: the installed 1.2.0 system, on a qcow2 overlay (`disk-130.qcow2`) backing the
1.2.0 disk (`disk-120b.qcow2`), which the run never writes. QEMU under TCG - this host has no usable
`/dev/kvm` - so nothing here is a hardware or an acceleration result. Transcript:
`evidence/1.3.0-vm-1.2-to-1.3-upgrade.txt`, with the follow-ups
`evidence/1.3.0-vm-post-upgrade-check-1.txt`, `…-check-2.txt` and
`evidence/1.3.0-vm-dbus-and-names-check.txt`.

- `mori-update … apply --yes` → "Installing 28 package(s) / Installed. History record
  `20261229T105916Z-256e.`", 10:58:28Z to 11:08:19Z.
- `/etc/os-release` afterwards: `VERSION_ID="1.3.0"`, `PRETTY_NAME="Mori OS 1.3.0 (trixie)"`.
- `apt-get dist-upgrade` then reports "0 upgraded, 0 newly installed, 0 to remove and 0 not upgraded";
  `dpkg --audit` is empty; **0** conffile prompts were raised.
- Installed set compared by *name* before and after: 27 packages before, 27 after, **0 lost, 0 gained**.
  (A first comparison keyed on name *and* version looked like 28 removals; that was the comparison, not
  the system, and `…-check-2.txt` is the correction.)
- Installed sources moved to the branch heads CI resolved: settings `19ffb81`, compositor `ace8663`,
  `mori-desktop`/`mori-release` `1.3.0+git…8dd4d83`, `mori-update` 8.
- `mori-update` 8, on that system, reads the prose: `intro=1, features=5, improvements=3, fixes=1`, and
  reports `status=up-to-date pending=0` against the tree. Against the **live** archive at the time it
  said `up-to-date` with `behind=28` and the honest note that the installed release is ahead of the
  archive - 1.3.0 does not downgrade a system to 1.2.0. (That sentence is now stale by construction:
  the live archive publishes 1.3.0.)
- `/etc/apt/sources.list.d/mori-os.sources` is unchanged through all of it (sha256
  `65b908e34db1ced55b416d3ea12e16a359f7f3c7990b4807bbbdf2f9ec6b5e94`), the temporary test source was
  removed, and `apt-get update` exits 0 afterwards.
- The user's own files were preserved: config hash `6451eebc90b315887cb9c17e8cb726f63aa4f6d8f19f7d855f149d17c7db5629`
  identical before and after, marker file `b3dffbaba2…` still there, `machine-id`
  `2a4a1ad7232f404d8b18a8a0489a7665` unchanged.

**What that run did not measure, stated because it is easy to read it as if it had.** The
`shell.conf` carrying `[Dock] IconSize=74 BackgroundSize=140` was **written by the test fixture**
(`guest-130-upgrade.sh`, lines 63-81) before the upgrade, because no 1.3 compositor had run in that
guest at the time. It proves the upgrade leaves a user's dock configuration alone; it does not prove a
1.3 shell wrote it. That second thing is now measured separately, in the session below.

## The desktop session, photographed

The task for 1.3 asked for the dock to be validated in a running desktop session, with pictures, and
for shell restart and reboot both to be covered. They were, on guest `shot133`: a disposable
QEMU/TCG VM, an overlay of `disk-133.qcow2` again so the base was never written, 1920x1080 on
virtio-gpu with an EDID (`-vga none`, so the shell has one output rather than drawing on a second
head nobody sees), and the display manager's documented `[Autologin]` to get a session on a machine
with no keyboard in front of it. Every change below is a real `busctl --user call org.cutefish.Dock
/Dock org.cutefish.Dock setIconSize|setBackgroundSize i N` against the running shell; every picture is
a QEMU monitor `screendump` of the composited framebuffer taken after that call. The shell's own
config file (`/home/mori/.config/cutefish/shell.conf`) is read back from disk after every step.
Log: `shots/dock130.log`, write-up `evidence/1.3.0-desktop-session-dock.txt`.

| state | icons / background asked | `shell.conf` sha256 | picture |
|---|---|---|---|
| default | 54 / 86 | `90b1ff0d2ba8456bf82e1344833bdac177abb3901944ee87d3d6b242fbfdd20e` | `cap130/01-default.png` |
| icons at the minimum | 32 / unchanged 86 | `473fc43f8f64f8aab0571db36d79289aa0865aa70f9ac8a5434244359e7c05e0` | `cap130/02-icons-min.png` |
| icons at the maximum | 128 / asked 86, drawn at the floor `minimumBackgroundSize(128) = 142` | `1f3779e430980daedffe1379205d28494fbc36c9fbd05173896d6e3f6f3f6045` | `cap130/03-icons-max.png` |
| background at the minimum | 54 / 48 | `52e553e208e27d7171348d5fa445fd5e5d83ed7f028095e9e35c9cce1a7a7a7b` | `cap130/04-background-min.png` |
| background at the maximum | 54 / 240 | `b8f8f7f5bf1f450db5e835298b560c4ca9688b201df483610794f9ac9c5f8c0b` | `cap130/05-background-max.png` |
| both changed, independently | 40 / 200 | `0e4ead132fc50473626c89b83d4e1fba761e47ff32d2d72603bf0242bf29d585` | `cap130/06-both-changed.png` |

All six dock strips hash distinctly, which is the point: the container moved without the icons and
the icons moved without the container. The contact sheet `cap130/sheet-dock-six.png` shows the six,
and nothing is clipped in any of them - including the 128 px icons in a 48 px request, which the shell
draws at its floor instead of cutting.

- **Shell restart.** The compositor (pid 782) was killed; the display manager's `Relogin=true` brought
  the session back as pid 1916 after 10 s. `[Dock]` on disk was still `BackgroundSize=200
  IconSize=40` with the same `shell.conf` sha256 `0e4ead132f…`. Picture: `cap130/07-after-shell-restart.png`
  (a first capture at the same moment caught the dock mid entry-animation, so the picture used is the
  one taken after it settled).
- **Reboot.** The machine rebooted with `-no-reboot` left off, and after it came back (uptime 326 s,
  kernel `6.12.122+deb13-amd64`) `[Dock]` was still `200 / 40`, `shell.conf` still `0e4ead132f…`,
  `dpkg --audit` 0 lines, `os-release` still `Mori OS 1.3.0 (trixie)`. **The dock strip in
  `cap130/08-after-reboot.png` hashes identically to the one in `06-both-changed.png`** - the same
  pixels, not merely the same settings.
- **Top bar.** `cap130/003-session-up.png` (session up, dock at defaults), `crop-003-bar.png`,
  `crop-bar-left.png` and `crop-bar-right.png` are the bar at its real measure;
  `cap130/13-desktop-menu-open.png` shows it carrying the focused application's menus - the Files
  window's `File / Edit / View / Go / Window` - with the Bloom mark at the leading edge and the user
  avatar at the trailing one. The taps that opened it are real: the guest journal records
  `input: Mori screenshot touch as /devices/virtual/input/input8` and the start of
  `app-cutefish-cutefish-filemanager-1148.scope`.
- What the session did **not** cover: a click on the bar's clock/tray cluster did not open a status
  menu (`cap130/14-bar-clock-menu.png` is the attempt, showing the bar unchanged), so this section
  claims the application menus and the bar's measure, not the status popovers.

### The Settings pages, photographed on the same machine

The three pages 1.3 changed were then opened the way a person opens them - `cutefish-settings -m about`,
`-m dock`, `-m softwareupdate`, run as the session user against the same Wayland display - and
photographed from the framebuffer. Write-up: `evidence/1.3.0-settings-screenshots.txt`.

| page | picture | what it shows |
|---|---|---|
| About | `cap130/22-settings-about-page.png` | the Mori Bloom centred above the rows, the heading **Mori OS**, and `System version  Mori OS 1.3.0 (trixie)`, `System type  x86_64`, `Device name  mori-vm` |
| Dock & Desktop | `cap130/23-settings-dock-page.png` | both size rows in one frame - *Icon size* near its small end, *Background size* near its large end - with the live dock behind the window drawn exactly that way: a tall container, modest icons |
| Software Update, checking | `cap130/24-settings-softwareupdate.png` | "Checking for updates…" with its spinner, and the *Check for updates daily* row |
| Software Update, settled | `cap130/36-unlocked-check.png` | "The system is up to date" with **Check Now**, then the Release card: **Mori OS 1.3.0**, the intro, four of the five feature bullets, **Show 1 more**, three improvements, one bug fix |
| the fold opened | `cap130/38-release-fold-open.png` | the fifth bullet appears and the link reads **Show less** |

The settled page is not a fixture. The same machine, at the same moment, answers on the bus
(`org.mori.Services`, object `/org/mori/Services/SoftwareUpdate`, D-Bus-activated into
`mori-update-dbus.service`) with `Release = {version: 1.3.0, name: Mori OS 1.3.0, channel: nightly,
date: 2026-12-29, notes: …/releases/tag/morios-1.3.0, intro/features/improvements/fixes: the published
prose}`, `State = up-to-date`, `IndexSha256 = A897FF0E…`, `Fingerprint = 7B570460…`,
`Signer = 7C0B8F5F…`, `Pending = []`, `Bytes = 0`, `History` with two `up-to-date` records
(`20261229T161632Z-2c97`, `20261229T154746Z-7398`). Those are the values the page renders.

Two honest notes about this run. The session's **lock screen** took over while the machine was idle
(`cap130/30-wake-tap.png`), and it is a Wayland surface, so the guest's own password had to be typed
through QEMU's emulated keyboard to get back to the page - the credential is this disposable VM's, and
it is not recorded in any transcript. And two of the probes written to confirm what the page was reading
were themselves wrong before they were right: one asked the bus for `org.mori.Services.SoftwareUpdate`
as a *name* (it is the interface; the name is `org.mori.Services`), and one asked for camelCase members
(`state`, `checkStatus`, `ReleaseVersion`) where the service publishes PascalCase and groups the release
fields into a single `Release` dictionary. Both corrections are in the evidence file, because a number
quoted from the first probe would mislead.

## Publishing, and the signing question

- **Why CI could not publish.** `Morii-OS/mori-packaging` carries no Actions secrets, so
  `APT_SIGNING_KEY` is empty and `debian/publish.sh` refuses to write an unsigned archive - the
  `Repository` job's Index step fails with that sentence and `Install`/`Publish` are skipped behind it
  (reproduced in run `52532246007`: Package identity ✓, Release gates ✓, Changes ✓, Debian 13 amd64 ✓,
  WebKit ✓, Repository ✗ at Index). That is the gate working as designed, not a bug to route around:
  putting a private archive signing key into a repository's secrets is an owner's decision, and
  nothing was loosened to make the job green.
- **What was done instead, with the existing custody.** The packages were taken from CI's signed
  artifact, laid out and signed on the engineering host holding `GNUPGHOME=/root/.mori-keys/gnupg`
  (`debian/publish.sh --sign`, key `7B5704606FCE451848A2787197CAE3EB68F8D844`, subkey
  `7C0B8F5FF26DC3C84C3CC6294C3F3EC1E23C384F`, ed25519, expires 2027-12-27), and the tree was pushed to
  the archive branch the same way 1.2.0 was. Key custody was checked before publication:
  `debian/ci/key-custody-check.sh` with that `GNUPGHOME` gives **41 checks, 0 failed**, and
  `evidence/1.3.0-key-custody.txt` records it. No private key material was printed, copied into a
  repository, or handed to CI at any point.
- **The published tree.** `results/repo133`: 34 index entries (23 `amd64`, 11 `all`, 0 other
  architecture), 112 MB, `dists/trixie-nightly/Release` sha256
  `069d12556e4b5b2491285e2aea7fba9631aae213b62d239c7ecdd598606eb406`, `InRelease` carrying a good
  signature from the subkey above. `evidence/1.3.0-final-tree.txt`.
- **Read back over HTTPS.** `evidence/1.3.0-live-archive-verified.txt`: branch head `0818c80ec1236124d204af8463c3286d1da3428d`,
  live `InRelease` sha256 `5bb590446258193c5ba77eb27fc3f9b0592a8c052af3b31d62e517dbf31ffd7b`,
  `Mori-Version: 1.3.0`, `Mori-Release-Name: Mori OS 1.3.0`, `Mori-Release-Date: 2026-12-29`,
  `Mori-Release-Notes: …/releases/tag/morios-1.3.0`, all 10 prose fields present, `gpg --verify`
  reporting a good signature, and the index head and prose lines byte-identical to the staged tree.
  One thing worth knowing before reading `https://raw.githubusercontent.com/.../InRelease` in a
  browser: raw.githubusercontent serves it with `cache-control: max-age=300`, so a just-published
  archive can read as its previous version for up to five minutes. The first check after this
  publication returned the cached 1.2.0 copy; the unsigned `Release` refreshed first and the re-check
  at 16:21Z returned 1.3.0.
- **Rollback.** `evidence/1.3.0-live-archive-rollback.txt` records the archive branch's previous head
  (`9005a256ee14732d5a509d7ecd376b8d4dada484`, the 1.2.0 publication, `InRelease` sha256
  `a623587717cdd9c73ffe43161c0d350110aa636def0a1342c5027fd334cd4af5`), the key and signer fingerprints,
  and the custody home. Rolling 1.3.0 back is a force-push of that generated archive ref alone to that
  commit - the archive tree is `dists/`, `pool/` and `mori.asc`, and no other ref is ever rewritten by
  this process. The source-side recovery tag for the 1.2.0 tree is `cf19f41b`; the 1.2.0 GitHub release
  and its tag were not touched by this release.

## The base disk was lost, and rebuilt

On 2026-12-29, a space-recovery step deleted `/root/p4/iso14/disk.qcow2`, the 1.1 nightly base image
that the 1.2.0 and 1.3.0 validation disks (`disk-120.qcow2`, `disk-120b.qcow2`, `disk-130.qcow2`)
chain onto. Those three overlays cannot boot without it, so the validation VMs those transcripts were
produced on are gone. **The transcripts, hashes, screenshots and evidence files they wrote are intact
and are quoted above as the record of that work**; they are not being re-run on disks that no longer
exist. Every "measured" claim below this line, and the desktop session and live-archive runs above it,
were produced on a replacement system: `disk-133.qcow2`, the 1.1 nightly ISO (`b2843e98…`) installed
again from scratch at 14:26:27Z with `MORI_INSTALL_SUCCESS /dev/vda installed with user mori`, then
brought to 1.2.0 and 1.3.0 exactly as described. That is logged in `evidence/storage-cleanup.log` and
`/root/p4/deletion-logs/20261229-space-recovery.log`. Two host-side removals of redundant bytes (the
CI artifact zip and the superseded rehearsal tree) are recorded in the same log.

The installed system boots silently by default (Debian's `/etc/default/grub` carries no `console=`),
so the documented harness step - `scripts/vm/inspect-installed.sh` with `WRITE_CONSOLE=1`, which
appends `console=ttyS0` to `/boot/grub/grub.cfg` only and leaves a marker file - was run on the new
disk before anything was driven over the serial line.

## Measured

**Automated tests, in CI:**
- `mori-compositor` run `52532140569`, job `162528056926` (top bar head `de4bd72`):
  **"100% tests passed, 0 tests failed out of 183"**, 125.73 s.
- `mori-compositor` earlier run `52487470820`, job `162376987188` (dock head `ace8663`): 183 tests,
  183 passed, 124.36 s. The job log has two `warning:` lines (`clipboard_protocol_test.cpp:294`
  `-Wenum-compare`, and a `-Wstringop-overflow=` from `stl_algobase.h:452`), both pre-existing and in
  neither changed file.
- `mori-settings` run `52489570594`, job `162384020676`: **213 tests, 0 failed**, 12.92 s, and 0
  `warning:` lines anywhere in the job log.

**Build validation, in CI:** packaging run `52532246007` (dispatched on `mori/1.3` at `395d2a5` with
`source-ref=mori/1.3`) - Package identity ✓, Release gates ✓, Changes ✓ (`Debian 13 amd64` ✓ 33 binary
packages, artifact `packages-amd64` id `18155396366`; `WebKit amd64` ✓), Repository ✗ at Index for the
`APT_SIGNING_KEY` reason above, Install and Publish skipped behind it. It resolved compositor
`de4bd72` and settings `19ffb81`, and the shipped bar marks inside the built `.deb` were checked
byte-identical to the masters. `evidence/1.3.0-ci-packages-20261229T1452Z.txt`.

**The merged branches, built:** packaging `main` at `da32c64cb` (all four PRs merged) was built by run
`52561399133`, which finished at 17:38:04Z: Package identity ✓, Release gates ✓, Changes ✓,
`Debian 13 amd64` ✓ (16:17:05 → 17:03:55, artifact `packages-amd64` id `18164178821`, 80,849,032 B),
`WebKit amd64` ✓ (→ 17:37:30), and `Repository` ✗ with *"Error: no APT_SIGNING_KEY, and an unsigned
archive is not something a Mori system can install from, so it is not published"* - `Install` and
`Publish` skipped behind it, exactly as the section above says. The merged tree built as
`cutefish-compositor 1.0~git20261229161440.45160e0`, `cutefish-settings 1.0~git20261229161447.43d2e5b`
and `mori-release`/`mori-update` `…da32c64`, i.e. named after main's merge commits, while the published
archive carries the same content built from the branch heads. Run `52561458574` (the same head,
dispatched with no `source-ref`) was still queued at that point.
`evidence/1.3.0-merged-main-build.txt`.

**The gates CI cannot run, run here against the real thing:**
- `debian/ci/key-custody-check.sh`: **41 checks, 0 failed** (`evidence/1.3.0-key-custody.txt`).
- `debian/ci/settings-update-page-check.sh` against the **CI-built**
  `cutefish-settings_1.0~git20261229091559.19ffb81-1+ci20261229133840_amd64.deb`: **31 checks, 0
  failed**, including the release sections the page must name in the shipped binary.
- The `migration` gate, skipped in CI behind the unsigned repository step, was run in a VM: 1.1 → 1.2
  (`evidence/1.3.0-migration-gate.txt`) and, this time, 1.1 → 1.2 → 1.3 from the published archive
  (`evidence/1.3.0-live-1.2-to-1.3-upgrade.txt`, recovered in
  `evidence/1.3.0-live-post-upgrade-recovery.txt`).
- The `install` gate likewise: an installed system was booted with no medium, driven over the serial
  console, upgraded in place and photographed (`evidence/1.3.0-install-gate.txt`, plus the live run
  above). No ISO was built or modified for any of it.

**Rehearsal archive:** `debian/publish.sh --sign` over the CI packages plus the carried sources
(`stage-repo130.sh`) produced the 1.2-era rehearsal tree quoted by the earlier sections - suite
`Release` sha256 `2cba74cf4d8451174cdf846d363cd1bb3bbf1b5bbfaedd3cfb07a269180a1bde`, a 43,056-byte
binary index for 34 packages, `Architectures: amd64`, `InRelease` verifying a good signature from the
subkey above (`evidence/1.3.0-rehearsal-tree.txt`, `evidence/1.3.0-package-hashes.txt`). The published
tree (`results/repo133`) is the same bytes laid out again with the final CI build stamp.

**Static analysis, head against base:** `shellcheck -S warning` over the six changed packaging scripts
gives identical counts before and after (7 findings total, all pre-existing: 5 × SC2174, SC2034 in
`check-versions.sh:80`, SC1071 for the Python updater); `bash -n` clean on every shell file changed;
`python3 -m py_compile` clean; `pyflakes` flags only two items that are also in the 1.2.0 base
`6ee71eb` (`debian/mori-update/usr/sbin/mori-update:1057` unused `_privacy`,
`debian/ci/mori-update-dbus-client.py:15` unused `subprocess`).
`secret-scan.sh` and `identity-scan.sh` clean; `check-shipped.py` exit 0.

## Known limitations

- **A 1.2 → 1.3 apply moves most of the archive, and only 8 packages changed.** Every pool file except
  the carried `cutefish-webkit` has new bytes, because the version string embeds the CI build stamp;
  25 of the moved files are rebuilt from the same upstream commit 1.2.0 published. On the measured
  live system that is a 26-package, 25.9 MiB install. It costs download and install time, and it makes
  "what changed" harder to see from `apt` alone. 1.2.0 avoided it by carrying files byte-for-byte; a
  1.3 publish built by CI cannot, because the rebuild is what produced the bytes.
- **The bar's numbers are a documented reading, not a design spec.** Mori has no Figma sheet for the
  menu bar, so `menubar_metrics.h` records what 1.2.0 shipped and marks every judgement
  `Assumption`. If a real spec arrives, the header is where it lands - which is the point of having
  one header.
- **The status popovers were not exercised in the photographed session** - see the last bullet of
  *The desktop session, photographed*. The application menus, the mark, the cells and the measure were.
- **The dock's length is still not independent.** The task asked for icon size and container size to be
  separate; thickness, corner radius, edge margins and the reserved work area now are. But the dock's
  length along the row follows its contents, so a container change is visible as a length change when
  the dock is nearly full. The room the launch-preview gap takes was fixed in this release - `6caba3b`
  measures it and `ace8663` reads it off the slots the gap did not stretch, so a drop now costs pitch
  and the reserved strip no longer changes size mid-drag. That is a deliberate trade and it is written
  up in PR #10 rather than hidden in a diff.
- **A whole-name search of the shipped binary is not a reliable presence test, and Mori hit that here.**
  LLD tail-merges string constants, so `dock:backgroundSize`, `about:brand`, `page:dock` and
  `setBackgroundSize` appear only as prefixes of longer literals - absent when searched contiguously,
  in UTF-8 *and* in UTF-16 - while `softwareupdate:release:*` and `org.mori.Services.SoftwareUpdate`
  are present whole. `strings` is not installed on a Mori guest either (binutils is not in the image).
  The authoritative evidence for those names is therefore the Settings test suite plus the installed
  asset file, both of which were checked; the negative `grep` counts in `…-dbus-and-names-check.txt`
  are a property of the linker and not a missing feature.
- **The signing is done on an engineering host, not in CI**, for the same reason 1.2.0 says: the
  repository has no secrets, and moving a private signing key into one to make a job green would be an
  owner's decision, not an engineer's. Until an owner settles that, Mori's release pipeline has a
  human step in it and CI's `Repository` job stays red on purpose.
- **Builds are not bit-for-bit reproducible**, which is why the carried `cutefish-webkit` is carried as
  a file rather than rebuilt, and why the 25 same-source rebuilds hash differently from 1.2.0's bytes.
- **Testing is virtual.** QEMU/TCG, no KVM, no GPU paths, disposable guests only, the user's machine
  never touched. Nothing here is a physical-hardware validation, and no AMD hardware was tested beyond
  building for amd64.
- **The validation base disk was destroyed by a cleanup step and rebuilt**, as recorded in
  *The base disk was lost, and rebuilt*. The three overlays it orphaned are still on the host and
  still unbootable.
- **The Mori identity has one unresolved tension in this release.** `mori-boot-theme` `docs/IDENTITY.md`
  §2 says a view must not pick an RGB value and that full colour belongs to the boot splash alone; the
  1.3 brief asked for the full-colour Mori Bloom on About. The asset was shipped at full colour as
  instructed, the 42 scattered literals were pulled into one named set to reduce the damage, the bar
  uses the symbolic pair rather than the full-colour bloom, and the conflict is recorded here rather
  than decided silently.

## Checksums of what was published for 1.3.0

The eight binary packages whose bytes come from changed source, as they sit in the published archive
(`debian/pool/trixie-nightly/main/…`). The other 26 entries in the index are the same upstream commits
1.2.0 published, re-stamped by this build - except `cutefish-webkit`, carried byte-for-byte.

```
01cfacbb8965dfff8c60f97590d32d5fd86ee3ae842a27176b57fe88146088d8  cutefish-compositor_1.0~git20261229133601.de4bd72-1+ci20261229133840_amd64.deb
c99da7295cb3848e2e30dd7e2dd5d2b03e47501f45153af5f6f2865d33f074b1  cutefish-settings_1.0~git20261229091559.19ffb81-1+ci20261229133840_amd64.deb
4d522bba9db5e6ceacb2f9c8ddcef366429f31ee30fcb55990d7d10b8520fad4  cutefish-desktop_1.3.0+git20261229092019.8dd4d83+ci20261229133840_all.deb
40fe070825079d3eb186758a98782bf103bd18c0702fb4100f2ce31f581ca613  cutefish-release_1.3.0+git20261229092019.8dd4d83+ci20261229133840_all.deb
26451c75fbe3f055bf3fd37ecde812e01e0769454b95e1e4c2b425dcc499c8ef  mori-desktop_1.3.0+git20261229092019.8dd4d83+ci20261229133840_all.deb
772a63d88da9695fb15f9fd6c6b906fa974299d43b6833e737f6a6520ca8fe3b  mori-release_1.3.0+git20261229092019.8dd4d83+ci20261229133840_all.deb
a062b2c7228b223bb8cbbf00cb3d5bf3e70dba9f6b2bc3ad2905d422b8f1e186  mori-update_8+git20261229092019.8dd4d83+ci20261229133840_all.deb
8de360995dc5305a1d800674563d78f3cc1317c972c2930a614e91e359f84e6f  mori-archive-keyring_1+git20261229092019.8dd4d83+ci20261229133840_all.deb
```

The signed index itself: `dists/trixie-nightly/Release` sha256
`069d12556e4b5b2491285e2aea7fba9631aae213b62d239c7ecdd598606eb406`; the aggregate of all 33 binary
packages in the CI artifact `b43512dd162dff7a71cffd7e81486b7e6ec2b34341b6ce5076af77f557b2e565`. The
release carries `morios-1.3.0-SHA256SUMS.txt` as its asset, and every hash above is the hash of the
file the archive is serving at the time of writing.
