# Mori OS 1.3.0

Mori OS 1.3.0 is the release where the desktop stops being a set of parts that were each styled on
their own. The dock's icons and the dock's background become two settings rather than one, the
Software Update page describes a release before it asks anybody to install it, and the screen that
answers "what is this computer running" says Mori and shows Mori's own artwork.

**This release is not published.** As of these notes, no `morios-1.3.0` tag exists, nothing has been
written to the archive branch, and the archive that installed systems read still names 1.2.0. The
numbers below come from the packages Mori CI built from the 1.3 branches and from a rehearsal
archive laid out and signed from those same bytes on a host holding the custody key.

Everything numbered below is either a change that is in the packages Mori builds, or a measurement
taken on them or on an installed system upgraded with them. Work that exists only on an unmerged
branch is still named as such, because a release note is read by someone deciding whether to install.

## What this release is

| | |
|---|---|
| Product | Mori OS 1.3.0 (`Mori OS 1.3.0 (trixie)`, `VERSION_ID="1.3.0"`) - measured on the upgraded system, not just in the recipe that writes it |
| Base | Debian 13 trixie, amd64 (x86_64) only |
| Archive | `https://raw.githubusercontent.com/Morii-OS/mori-os/archive/debian` (unchanged; 1.3.0 is not in it yet) |
| Suite / component / architectures | `trixie-nightly` / `main` / `amd64` |
| Signing key | primary `7B5704606FCE451848A2787197CAE3EB68F8D844`, signer `7C0B8F5FF26DC3C84C3CC6294C3F3EC1E23C384F`, valid until 2027-12-27T12:00:00Z |
| Built from | `Morii-OS/mori-packaging` `mori/1.3` at `8dd4d83`; `Morii-OS/mori-settings` `mori/1.3` at `19ffb81` (PR #9, base `main` `ab06c06`); `Morii-OS/mori-compositor` `mori/1.3` at `ace8663` (PR #10, base `main` `2c8c25e`). No 1.3 branch has been merged into `main`. |
| Packages | 34 binary packages in the index, the same 34 names 1.2.0 published - none added, none removed. 8 carry a source change for this release, 25 are the same upstream commit rebuilt with a new build stamp, and 1 (`cutefish-webkit`) was carried byte-for-byte. |
| Release identity | stamped into `dists/trixie-nightly/Release` **before** it is signed, from `mori-packaging/debian/release-info`, now including the prose below |
| State | built and tested in CI; signed and installed in a disposable VM; **not published** |

## What is in it

### 1. The dock has two sizes, and they are two settings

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
| the shell restarts | `DockTest.BothDockSizesComeBackAfterTheShellRestarts`, and `DockTest.AFileFromBeforeTheBackgroundSizeKeepsItsDock` for a file written before the key existed |
| the machine reboots | **not run** for 1.3.0 - see *Known limitations* |

### 2. A release can say what is in it, and says it inside the signature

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
staged index for 1.3.0 carries 15 `Mori-*` fields - the five 1.2.0 already had, plus the intro, 5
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
  only `version`, `name`, `channel`, `notes` and `date`. That was measured on the upgraded VM before
  the upgrade ran: updater 7 discovered and authenticated 1.3.0 - `status=available`, `pending=28`,
  `bytes=27168444`, the right signer - and reported **no** intro, features, improvements or fixes. It
  is not a defect in 7; it is the skew the release notes are packaged to survive.
- **Security fixes are machine facts, not prose.** They come from `XB-Mori-Security` in the index and
  the `SecurityCount` property, so a release cannot claim a security fix the archive did not flag.
  This release flags none: `security-config` (51 checks, 0 failed) passes with no entries, and the
  upgraded system measured `SecurityCount = 0`.

### 3. Settings › Software Update describes the release, then offers the install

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
  system that had just taken 28 packages, not a success claim. `SecurityCount` on the same system was
  `0`, matching the index.

### 4. The About page says Mori, in Mori's own artwork

`src/images/logo.svg` - the Cutefish eye, inherited from upstream - is deleted from the tree
(`5a959cb`), and `src/images/mori-bloom.svg` (sha256
`0f672e509f65e2e1cdf2937119fca0967a30298acf24a6c8635fc1571f3bb554`) is installed with the package and
drawn at the top of About, centred above the rows at every window width
(`CarriesTheMoriBloom`, `InstallsNoLogoOfTheDesktopItDerivesFrom`, `SitsCentredAboveTheRowsAtEveryWidth`).
On the upgraded guest the asset was present at that sha256 and `logo.svg` was not installed at all.

`9ef7da0` cleared the remaining strings that introduced Mori as something else. Upstream attribution
is intact: the copyright headers in both C++ trees still name Reion Wong and the BSD-3-Clause
licence, and `docs/LICENCES.md` in the release repository still carries the derivation.

### 5. One set of surface colours, named

`src/window/pagetints.h` (`e962171`) is one set of twelve named hues - `blue`, `sky`, `indigo`,
`violet`, `teal`, `sage`, `green`, `orange`, `amber`, `rose`, `grey`, `graphite` - and it replaces 42
colour literals across `src/window/pagelist.cpp`, the Appearance page and the Network page, which had
drifted to sixteen spellings including six blues within a few steps of one another. What is left was
left on purpose: 17 further colour literals outside the set - 6 in `wallpapergrid.cpp`, 4 in
`widgets/colors.cpp` (the palette mixer), 2 each in `picturedialog.cpp` and `rowicon.cpp`, 1 each in
`userrow.cpp`, `iconbutton.cpp` and `timezonedialog.cpp` - and the `kSwatchColors` hex table in
`wallpapergrid.cpp`, which is data a person picks from rather than a view choosing a colour.

## What is not in 1.3.0

- **No top bar change.** The 1.3 compositor branch is eight commits and 621 insertions, all of them in
  `src/shell/dock/` and `tests/shell/`. The top bar is what 1.2.0 shipped.
- **Nothing merged.** PR #10 (compositor) and PR #9 (settings) are open against `main`; `main` still
  holds `2c8c25e` and `ab06c06`, which is what 1.2.0 published.
- **Nothing published.** The live archive still reports Mori OS 1.2.0, and the `morios-1.2.0` release
  and its archive branch head `9005a256e` are untouched.
- **No new artwork and no replacement identity.** 1.3.0 uses the existing Mori Bloom; it does not add
  a logo.
- **No control over the dock's length.** Its length along the row still follows its contents - see
  *Known limitations*.
- **No ARM64**, anywhere. The rehearsal tree's index says `Architectures: amd64`, the pool holds 23
  `amd64` and 11 `all` packages and 0 of anything else, and the `release-identity` gate (43 checks, 0
  failed) is what enforces that.
- **No ISO.** 1.3.0 is an update to what is installed, and no image was built or modified to validate it.
- **Two gates not run**: `migration` (needs a Debian 13 container this host does not have) and
  `install` (skipped in CI behind the unsigned repository step). They are named, not assumed.

## What a 1.2.0 system sees (measured)

Against the signed rehearsal tree, from inside a 1.2.0 guest, with the updater 1.2.0 actually ships:

- `mori-update status` → `status=available`, `pending=28`, `bytes=27168444`, signer
  `7C0B8F5FF26DC3C84C3CC6294C3F3EC1E23C384F`; the release prose fields empty, for the reason above.
- An index whose `Signed-By` is not the configured keyring is `blocked` with the mismatch named
  ("is Signed-By /tmp/forged-empty.gpg rather than /usr/share/keyrings/…") and nothing offered.
- `apt-get install --dry-run mori-desktop` resolved to
  `1.3.0+git20261229092019.8dd4d83+ci20261229092231` - the archive and apt agree about the target.

## The upgrade, measured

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
  reports `status=up-to-date pending=0` against the tree. Against the **live** archive it says
  `up-to-date` with `behind=28` and the honest note that the installed release is ahead of the archive -
  1.3.0 does not downgrade a system to 1.2.0.
- `/etc/apt/sources.list.d/mori-os.sources` is unchanged through all of it (sha256
  `65b908e34db1ced55b416d3ea12e16a359f7f3c7990b4807bbbdf2f9ec6b5e94`), the temporary test source was
  removed, and `apt-get update` exits 0 afterwards.
- The user's own files were preserved: config hash `6451eebc90b315887cb9c17e8cb726f63aa4f6d8f19f7d855f149d17c7db5629`
  identical before and after, marker file `b3dffbaba2…` still there, `machine-id`
  `2a4a1ad7232f404d8b18a8a0489a7665` unchanged.

**What that run did not measure, stated because it is easy to read it as if it had.** The
`shell.conf` carrying `[Dock] IconSize=74 BackgroundSize=140` was **written by the test fixture**
(`guest-130-upgrade.sh`, lines 63-81) before the upgrade, because no 1.3 compositor had run in that
guest at the time. It proves the upgrade leaves a user's dock configuration alone; it does not prove
that a 1.3 shell wrote it, and no dock in this release was sized by a person moving a slider in a
running session.

## Upgrading from 1.2.0

Nothing new to type. On a 1.2.0 system:

```
mori-update status     # what is offered, and by which key
mori-update apply      # downloads, verifies the hashes named in the signed index, installs
```

or the same thing from Settings › Software Update. The order the packages arrive in matters and is
handled by one apply: `mori-update` 8 comes with `mori-desktop`/`mori-release` 1.3.0, so the system
gains the reader for the prose at the same moment it gains the release the prose describes. A 1.2.0
system can discover 1.3.0 with the updater it already has (measured above) - it just cannot show what
1.3.0 says about itself until 1.3.0 is installed.

## Measured

**Automated tests, in CI:**
- `mori-compositor` run `52487470820`, job `162376987188`: **183 tests, 183 passed**, 124.36 s. The job
  log has two `warning:` lines (`clipboard_protocol_test.cpp:294` `-Wenum-compare`, and a
  `-Wstringop-overflow=` from `stl_algobase.h:452`), both pre-existing and in neither changed file.
- `mori-settings` run `52489570594`, job `162384020676`: **213 tests, 0 failed**, 12.92 s, and 0
  `warning:` lines anywhere in the job log.

**Build validation, in CI:** packaging run `52490042884`, dispatched on `mori/1.3` with
`source-ref=mori/1.3`:
- `Changes` resolved the branch refs to the commits above - settings
  `19ffb812d5a21661c41caec922307e0a5f37cd0d`, compositor `ace8663e32f28d36f8a711c54b5d5031e4016467` -
  which is what the new `source-ref` dispatch input (`dda1338`, `8dd4d83`) is for, since the 1.3
  branches are not in `main`.
- `Debian 13 amd64` built 33 binary packages (artifact `packages-amd64`); `WebKit amd64` built.
- `Release gates`: **12 passed, 0 failed, 4 not run, of 16** - release-identity 43, security-config 51,
  updater-files, updater 97, dbus 223, publish 95, publish-archive 43, iso-archive 86, live-archive 19,
  each with 0 failures. Not run there: `settings-page`, `key-custody`, `migration`, `install`.
- `Repository` **failed** at its Index step: *"no APT_SIGNING_KEY, and an unsigned archive is not
  something a Mori system can install from, so it is not published."* `Morii-OS/mori-packaging` has no
  Actions secrets, so CI cannot sign; nothing was weakened to make the job green. Everything downstream
  of it (`Checksums`, `Attest`, `Upload repository`, the `Install` job) was skipped as a result, and
  `Publish` was skipped because the dispatch did not ask for it.

**The two gates CI cannot run, run here against the real thing:**
- `debian/ci/key-custody-check.sh` with `GNUPGHOME=/root/.mori-keys/gnupg`: **41 checks, 0 failed** -
  record, keyring, package and served `InRelease` all agree, the revocation certificate is class 0x20,
  a real `apt` refuses `REVKEYSIG`, `mori-update` refuses it too, the production key is still state
  `u`, and the keyring files are unchanged. Log: `/tmp/custody.log`.
- `debian/ci/settings-update-page-check.sh` against the **CI-built**
  `cutefish-settings_1.0~git20261229091559.19ffb81-1+ci20261229092231_amd64.deb`: **31 checks, 0
  failed**, including the release sections the page must name in the shipped binary.

**Rehearsal archive:** `debian/publish.sh --sign` over the CI packages plus the carried sources
(`stage-repo130.sh`) produced the tree this section quotes - suite `Release` sha256
`2cba74cf4d8451174cdf846d363cd1bb3bbf1b5bbfaedd3cfb07a269180a1bde` at 4,694 bytes, a 43,056-byte
binary index for 34 packages, `Architectures: amd64`, and an `InRelease` that verifies a good
signature from the subkey above. `evidence/1.3.0-rehearsal-tree.txt`,
`evidence/1.3.0-package-hashes.txt`.

**Static analysis, head against base:** `shellcheck -S warning` over the six changed packaging scripts
gives identical counts before and after (7 findings total, all pre-existing: 5 × SC2174, SC2034 in
`check-versions.sh:80`, SC1071 for the Python updater); `bash -n` clean on every shell file changed;
`python3 -m py_compile` clean; `pyflakes` flags only two items that are also in the 1.2.0 base
`6ee71eb` (`debian/mori-update/usr/sbin/mori-update:1057` unused `_privacy`,
`debian/ci/mori-update-dbus-client.py:15` unused `subprocess`).
`secret-scan.sh` and `identity-scan.sh` clean; `check-shipped.py` exit 0.

## Known limitations

- **The notes URL in the staged index points at a release that does not exist yet.** Measured:
  `GET /repos/Morii-OS/mori-os/releases/tags/morios-1.3.0` → 404. `publish.sh` validates that the URL
  *is* a Mori release page and `mori-update` refuses a foreign one, but neither can check that the tag
  has been created. The tag and its release body must exist before the archive is published, or the
  link every installed system is handed is a 404.
- **A 1.2 → 1.3 apply moves 33 of the 34 packages, and only 8 of them changed.** Every pool file
  except the carried `cutefish-webkit` has new bytes, because the version string embeds the CI build
  stamp; 25 of those 33 are rebuilt from the same upstream commit 1.2.0 published. On the measured
  system that is a 28-package, 27,168,444-byte install, of which the eight packages that actually
  changed are 4,436,252 bytes. It costs download and install time, and it makes "what changed" harder
  to see from `apt` alone. 1.2.0 avoided it by carrying files byte-for-byte; a 1.3 publish built by CI
  cannot, because the rebuild is what produced the bytes.
- **No desktop-session validation of any of it.** The two dock sizes, the release page and the About
  branding are measured by 183 compositor tests and 213 Settings tests (offscreen Qt), by the 31-check
  gate against the shipped binary, and by what an installed system reports over D-Bus. Nobody moved
  these sliders on a screen and looked at the result for this release, and no screenshot of the 1.3
  dock or the 1.3 update page is being claimed.
- **Shell restart and reboot for the dock settings are not both covered.** Scenario "the shell
  restarts" is covered in code - `BothDockSizesComeBackAfterTheShellRestarts` writes both sizes,
  destroys the shell object and reads them back - and the upgrade preserved a config file containing
  both keys. Scenario "the machine reboots" was **not** run: the 1.3 VM session never rebooted, and
  `-no-reboot` was left in force deliberately so a panic ends the run rather than looping it.
- **Min/max clipping is reasoned about and tested, not photographed.** `minimumBackgroundSize` and
  `largestBackgroundSize` are what make the ends of both ranges safe, and `TheBackgroundSizeHasARangeAndAFloorThatDoesNotClip`
  and `TheSmallestIconsClearTheSmallestContainer` assert the geometry. Whether a 128 px icon in a 48 px
  request looks *right* on a panel is a judgement about pixels nobody has looked at.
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
  owner's decision, not an engineer's.
- **Builds are not bit-for-bit reproducible**, which is why the carried `cutefish-webkit` is carried as
  a file rather than rebuilt, and why the 25 same-source rebuilds hash differently from 1.2.0's bytes.
- **Testing is virtual.** QEMU/TCG, no KVM, no GPU paths, disposable guests only, the user's machine
  never touched. Nothing here is a physical-hardware validation, and no AMD hardware was tested beyond
  building for amd64.
- **The Mori identity has one unresolved tension in this release.** `mori-boot-theme` `docs/IDENTITY.md`
  §2 says a view must not pick an RGB value and that full colour belongs to the boot splash alone; the
  1.3 brief asked for the full-colour Mori Bloom on About. The asset was shipped at full colour as
  instructed, the 42 scattered literals were pulled into one named set to reduce the damage, and the
  conflict is recorded here rather than decided silently.

## Checksums of what was built for 1.3.0

The eight binary packages whose bytes come from changed source in the signed rehearsal tree. The other
26 entries in the index are the same upstream commits 1.2.0 published, re-stamped by this build -
except `cutefish-webkit`, carried byte-for-byte.

```
b9698df1ffaec611634ce0ad398ceb0b6b06a837bd6dfbe99fb6b450e860ff74  cutefish-compositor_1.0~git20261229090446.ace8663-1+ci20261229092231_amd64.deb
492ef6b7aee9c806cd3dd8a2cb5bd6c3fb10807c1d107bac3805610aed5f6cb2  cutefish-settings_1.0~git20261229091559.19ffb81-1+ci20261229092231_amd64.deb
f942185a7140b35190640f62f16758670841cf59c8274a27e9f89243ed62bbbc  cutefish-desktop_1.3.0+git20261229092019.8dd4d83+ci20261229092231_all.deb
982b6422de6773bb4be4f1fca7d118f4693ed263a3666a0fcf9f90b70a07102a  cutefish-release_1.3.0+git20261229092019.8dd4d83+ci20261229092231_all.deb
88709d612781de882cdc0dc777afc79fb17b15571c1936476191b75d502dd5a4  mori-desktop_1.3.0+git20261229092019.8dd4d83+ci20261229092231_all.deb
5dc9371f949f040df52621ca0501e822e691891ccc0e300f312b8fa25f64cd12  mori-release_1.3.0+git20261229092231_all.deb
60662a7fe006c0cd3c87704db78a36464c61e51ee87a4c96fba8944e09b595e4  mori-update_8+git20261229092019.8dd4d83+ci20261229092231_all.deb
0beca21e1293b708fe066deb010f9678e2a934bc0911dc21fb845f7782c3d2af  mori-archive-keyring_1+git20261229092019.8dd4d83+ci20261229092231_all.deb
```

The rehearsal tree is not the published archive and nothing in this file should be read as saying it is.
