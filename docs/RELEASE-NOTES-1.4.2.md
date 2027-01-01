# Mori OS 1.4.2

Mori OS 1.4.2 is the second stable release of the 1.4 desktop. It is published to the
same **stable** suite under the same **stable** channel, and a machine sitting on
`1.4.1` is updated into it in place — 26 packages upgraded, nothing removed, no
reinstall, no downgrade.

**What this release is, and what it is not.** It is the Control Center rebuilt as one
body of glass rather than a tray of cards, the dock held by the middle of its own icons,
the application tiles redrawn to the shapes their reference sheet gives them, the system
font asking for SF Pro before anything else, and Software Update naming the archive a
machine actually reads. It is **not** a new major desktop and it is not `1.5`. Three
areas that 1.4.1 already shipped — the display manager's login and keyring path, the
boot splash, and the wallpaper set — are carried forward unchanged and are re-verified
here rather than re-claimed.

Every result below was measured in CI, in a disposable Debian 13 amd64 guest running the
published packages, or against the published bytes. **No physical machine was touched,
and none is claimed**: the developer's own laptop still runs `1.4.1` and was not read,
updated or rebooted as part of this release.

## What this release is

| | |
|---|---|
| Product | Mori OS 1.4.2 — `VERSION_ID="1.4.2"`, read out of the installed guest: `PRETTY_NAME="Mori OS 1.4.2 (trixie)"` |
| Package version | `1.4.2+git20261231210733.aaea4ba+ci20261231215043` for `mori-desktop`, `mori-release` and `cutefish-desktop` — the version CI built and the guest installed |
| Base | Debian 13 trixie, **amd64 (x86_64) only**. No ARM architecture, script, path or package string was introduced in 1.4.2 |
| Suite / component | `trixie-stable` / `main` |
| Channel | `stable`. `mori-update channels` in the upgraded guest answered `this machine stable / suite trixie-stable`, read from that machine's own apt sources |
| Release identity | stamped into `dists/trixie-stable/Release` **before** signing: `Mori-Version: 1.4.2`, `Mori-Channel: stable`, `Mori-Release-Date: 2026-12-31`, notes link `https://github.com/Morii-OS/mori-os/releases/tag/morios-1.4.2` |
| Signing key | primary `7B5704606FCE451848A2787197CAE3EB68F8D844`, signer `7C0B8F5FF26DC3C84C3CC6294C3F3EC1E23C384F`. The private key stays in the established custody home; it appears in no repository, no CI secret and no artifact |
| 1.2.0 / 1.3.0 / 1.4.0-rc1 / 1.4.1 | untouched. Their releases, tags and assets are exactly as they were; no tag was moved, no history rewritten, nothing force-pushed to a source branch |
| Update path | `1.4.1` → `1.4.2` over the signed archive, by Software Update or by `apt` on a terminal. Measured in the guest below |

## What changed since 1.4.1

Thirteen commits in `mori-compositor`, three in `mori-settings`, two in `mori-core`, one in
`mori-icon-theme`, two in `mori-packaging`. Each line is the commit, not a plan. Each count
is taken against the revision the `1.4.1` packages were built from, which is the revision a
machine actually ran.

### 1. The Control Center is one body, not a tray of cards

`mori-compositor` `9aeb164` replaced the rectangle-behind-a-tray drawing with a single
glass body whose groups, pills and the necks joining them are cut from the same shape,
and whose sections arrive in order rather than all at once. `66056c9` gave the body the
same room above and below it as at its sides, and `52f2ada` wrote the joined body's
corner radius down as a design token with the reason for it, so the value is not repeated
in a component. `091fe37` fixed a comment in a build file to the form CMake actually
reads. `34834d4`, `579d324` and `8641ee2` are the panel's own capture plumbing: the
library names the capture service it asks, the artwork path goes through a shared helper,
and a call that was one bracket short.

The tests moved with it: `b2c85e8` measures the panels against the body rather than
against the tray they came from, `e084e16` measures a panel that has already gone while it
is still drawn, and `64e1f7e` corrected the separate-grid count, which had been taken with
four discs and one row.

### 2. The dock is held by the middle of its icons

`mori-compositor` `fd8ff9a` anchors the container to the middle of the icon row and closes
it up to that row, so the background grows equally on both sides and can never become
thinner than the icons it carries; `e279e63` separated the middle the container is held by
from the icons themselves, and `85071d2` stopped a test reading the dock's rectangle as a
width when it asked for a height. `mori-settings` `3c7e25b` made the container slider
reach the row it holds, with the floor the shell uses — icons plus a quarter of the icon
size on each side — rather than a number the page invented.

The ranges the page offers are the shell's own: icon size 32–128, background 32–240,
icon spacing 0–48, edge spacing 0–64.

### 3. Software Update names the archive this machine actually reads

`mori-packaging` `31cd999` made the updater read the suite off the machine's own apt
sources instead of assuming one; `mori-settings` `909e982` shows that suite on the page,
and `57bf436` adds when the suite's source last changed and makes a stable machine's
archive agree with itself.

Measured with the `suite` key **removed** from `/etc/mori-update/config.json`, so nothing
was configured to be echoed back: the updater answered `suite: trixie-stable / amd64 (from
this machine's apt sources)` and `mori-update channels` said its suites are "read from
this machine's own apt sources". The configuration file was restored from the backup the
script took before the test.

### 4. The system font asks for SF Pro first, and falls back honestly

`mori-core` `efb2433` puts SF Pro at the head of the family list Mori asks fontconfig for,
and `e78129b` gave the fontconfig test the family list it writes. No SF Pro font file is
shipped, installed or redistributed anywhere in Mori — the request is a preference, and
where the face is not present fontconfig answers with what is.

In the 1.4.2 session, inside the running desktop, `fc-match -s sans-serif` answered
`Inter-Regular.otf: "Inter" "Regular"`. SF Pro is absent from that machine, which is the
expected result on a system that does not ship it, and it is recorded here as the fallback
rather than as the feature working. The weight control is the service's own number:
`setSystemFontWeight 400` and `600` were each answered by `org.cutefish.Services` and each
read back from `services.conf` as `FontWeight=400` and `FontWeight=600`.

### 5. The application tiles are the objects the sheet shows

`mori-icon-theme` `ce24fcf2` redrew the tiles as the objects their reference sheet
depicts them as. The installed package carries 2239 image files under
`/usr/share/icons/Cutefish`, and that name is what a machine ships with, so the tiles are
what the dock draws: all ten of them, the divider and the trash, in a session started in
the light tone and in a session started in the dark one.

One thing this release found on the way and records rather than hides. The pointer shapes
are installed as `/usr/share/icons/Mori` and `/usr/share/icons/Mori-dark` — beside the icon
themes, which is where libXcursor looks — and each of those directories carries an
`index.theme` with an `[Icon Theme]` section and no icon directories at all. So `Mori` and
`Mori-dark` are selectable *as icon themes*, and choosing one costs the desktop its icons:
a session started with `IconTheme=Mori` drew eight of the dock's ten tiles blank, because
the name resolves to a theme that holds no application icons and inherits only `hicolor`.
The same value in the light tone still drew all ten, which is why the light frames below
look whole while the dark frames taken alongside them did not. That session was then put
back on the shipped `Cutefish` name and restarted, and the same dock drew all ten tiles in
the dark tone too. The shipped default is sound. What is not sound is that a person can
pick a pointer theme's name out of the icon theme list, and this release does not claim to
have fixed that.

### 6. One visual theme, measured against one scale

`52f2ada` is the compositor-side half of this: the corner the joined body draws is a
token with a written reason, and a component that owns a radius of its own fails the
build, with one recorded exception. Every corner the shell draws in 1.4.2 comes from that
scale.

### 7. The release itself

`mori-packaging` `8e2d62b` and `aaea4ba` set the version to 1.4.2 across the packaging,
wrote the changelog entry and filled `debian/release-info` with the suite
(`trixie-stable`), the version, the channel (`stable`), the notes link and the release
date, so the identity a machine is told comes from the same file that lays the archive
out.

### Carried forward from 1.4.1, not re-claimed

`mori-display-manager` is the same build as 1.4.1 (`f5170db`), so the login and keyring
work — including the autologin switch being a harness decision rather than a shipped
default — belongs to 1.4.1. So does the Plymouth theme (`mori-boot-theme`, `d4bab5a`):
the boot was filmed again for this release and is described below, but no new claim is
made about it. The wallpaper set is the same `mori-wallpapers` build (`953b056`) that
1.4.1 shipped.

## The upgrade from 1.4.1, measured

Run in the disposable guest, on a disk that had been installed with 1.4.1 and was then
pointed at the published 1.4.2 archive. Nothing in this section is a simulation: the
switch and the apply were two separate runs against the served bytes.

Switching the machine to the new suite:

| Check | Answer from the machine |
|---|---|
| `apt-get update` against the signed index | exit 0 |
| `mori-desktop` | Installed `1.4.1+git…81920d5`, Candidate `1.4.2+git20261231210733.aaea4ba+ci20261231215043` |
| `apt-get -s dist-upgrade` | `26 upgraded, 0 newly installed, 0 to remove`; nothing is removed; no Essential package is removed |
| `mori-update channels` | `this machine stable / suite trixie-stable` |
| `mori-update verify` | signed by `7C0B8F5F…384F`, ship key `97CAE3EB68F8D844`, release 1.4.2 |

Applying it:

| Step | Answer from the machine |
|---|---|
| `mori-update check` | `26 update(s) … 33.4 MiB, channel stable: release: 1.4.2` |
| `mori-update apply --yes` | `Installed. History record 20261231T230417Z-cbaf.` |
| `apt-get -y dist-upgrade` afterwards | `0 upgraded` — nothing was left half-done |
| `dpkg --audit` | empty |
| `/usr/lib/os-release` | `PRETTY_NAME="Mori OS 1.4.2 (trixie)"`, `VERSION_ID="1.4.2"` |
| `mori-update status` | up to date, release 1.4.2; the history entry names the signing key |
| after a reboot | the machine came back on 1.4.2 holding `~/.config/cutefish/shell.conf`, `services.conf` and `compositor.conf`, with `DarkMode=false` and `FontWeight=400` as they were left, and the wallpapers installed as light/dark pairs under `/usr/share/backgrounds/cutefishos` |

## The desktop, as it was actually seen

The guest is a disposable Debian 13 amd64 machine (QEMU/TCG, no KVM, UEFI, two emulated
display devices, no 3D acceleration) running the published packages: `cutefish-compositor
1.0~git20261231212833.64e1f7e`, `cutefish-settings 1.0~git20261231191001.57bf436`,
`mori-desktop 1.4.2+git…aaea4ba`, `mori-icon-theme 1.1~git…ce24fcf`, `mori-wallpapers
1.1~git…953b056`, `mori-update 8+git…aaea4ba`.

Seen and kept as frames:

* the desktop with the bar carrying the Bloom, the focused application's titles, the
  network speed, the notification count, the tone control, the Control Center control and
  the clock, over the `bloom-drift` wallpaper, and the dock holding the 1.4.2 tiles and
  the trash;
* the same desktop in the other tone, in a session that started with `DarkMode=true`
  already stored: the wallpaper on screen is the dark member of the pair, the bar's own tone
  label reads `Dark`, and the dock draws all ten tiles, the divider and the trash — the same
  ten the light session draws, on the dark plate;
* the twelve concepts the service lists — `bloom-drift`, `petal-meadow`, `fold-horizon`,
  `meridian-rings`, `strata`, `bloom-aperture`, `tide`, `lattice`, `night-bloom`,
  `quiet-centre`, `petal-orbit`, `fold-split` — each as a light and a dark file;
* the login screen before a session: the wallpaper, `Thu Dec 31`, a large clock, the Bloom
  and an "Enter Password" field;
* the boot splash on both emulated display devices: black, the Bloom mark, **no progress
  bar**, and a clean transition into the greeter;
* **the Control Center, open, drawn by the compositor.** This is the piece 1.4.1 could
  not show. It was opened the way a person opens it — a click on the bar's Control Center
  control — through QEMU's emulated PS/2 mouse, which reaches the guest as ordinary
  pointer events through libinput, with no debug interface involved. Once the reveal had
  finished the panel showed Ethernet/Connected, a media row reading "Not Playing" with
  previous, play and next, Dark Mode/On, Do Not Disturb/Off, Power/Balanced, Night Shift/Off,
  Screenshot, Record Screen/Off, Caffeine/Off, and the Lock, Suspend, Restart and Shut Down
  row along its bottom edge. A second frame, caught a moment after an earlier click, holds
  the same body with the Night Shift and Caffeine modules not yet arrived — the panel does
  come in sections, and both frames are kept. It was captured in both tones, and in the
  light capture the panel's own Dark Mode module reads **Off**, which is the state the
  machine was in. Clicking outside it dismisses it.

Getting the pointer onto the control took one setting: the guest's
`~/.config/cutefish/compositor.conf` was given `[Mouse] accelerationProfile=true`, which
is the shell's own flat-acceleration switch, so that the emulated mouse's counts and the
pointer's pixels are the same number. Without it the pointer moved at a varying fraction
of what was asked and never landed.

## Not seen, and not claimed

* **The shell's own D-Bus service names are not owned in a live 1.4.2 session, and this
  is the release's real open finding.** In a clean single-session boot — one compositor,
  one logind session, nothing left over — the compositor logs, within the same second:
  `Cannot own org.cutefish.Osd`, `…Dock`, `…ClipboardHistory`, `…Screenshot`,
  `…Launchpad`, `…MenuBar`, and `Cannot offer org.cutefish.SecretAgent`. `busctl --user
  list` confirms it: every other session process has a bus connection and the compositor
  has none, while the same process is on the **system** bus (it activates
  `org.freedesktop.UPower` there). The bus itself is not at fault — an ordinary client
  asking `org.freedesktop.DBus.RequestName` for a free name is granted it. So the
  interfaces Settings drives to change the bar and the dock **while they are drawing** are
  unreachable in this session, and the calls that would have produced a before/after pair
  of dock sizes were refused with `ServiceUnknown`, four at each end of the range. The
  evidence is kept as `evidence-142-dbus-names.txt` alongside this release's capture
  record. What this means for a person: the dock and bar keep the numbers stored in
  `shell.conf`, and a change made in Settings does not visibly reach the running shell.
  The 1.4.1 notes record those same settings being driven over D-Bus successfully; in the
  session measured for 1.4.2 they are not, and that disagreement is stated here rather
  than smoothed over.
* **A dock that is visibly resized on screen.** For the reason above. The dock's geometry
  is evidenced by the compositor's own tests — the symmetry and centre assertions in
  `tests/shell/dock_test.cpp`, which run against a real bus in CI — and by the frames of
  the dock as it draws itself at its stored numbers, not by a pair of pictures.
* **The Control Center opened by injected keys or by the compositor's debug interface.**
  `org.cutefish.WindowDebug1` is not owned either, so the compositor's own input-injection
  methods were unavailable. The click described above is the pointer path, not that one.
* **The tone changing back, on screen.** `setDarkMode false` was answered and stored, the
  Control Center restyled to light and its module read `Off`, but the wallpaper on screen
  and the bar's tone label stayed on the tone the shell had started with for several
  minutes. Light → dark changed the wallpaper live; dark → light did not finish in the
  window measured. Recorded as observed.
* **The Software Update page as a person sees it.** The updater behind it was run end to
  end from the command line — channel, suite detection, verification, upgrade, history,
  `os-release` — but the Settings page itself was not opened on screen.
* **SF Pro as the rendered face.** Measured: it is asked for, and on a machine that does
  not carry it fontconfig answers Inter. No proprietary font is shipped.
* Anything that needs a physical panel, a touchpad, a battery, Wi-Fi hardware,
  hibernation, GPU acceleration, or a person's own machine. The guest ran llvmpipe on
  emulated VGA and virtio-gpu; nothing here says anything about real graphics hardware.

## Tests and gates

| What | Result |
|---|---|
| `mori-compositor` CI run 53041213670 on `64e1f7e` | `100% tests passed, 0 tests failed out of 185`, including the dock symmetry and centre assertions, the Control Center body assertions and the corner-token rule |
| `mori-packaging` CI run 53043681752 on `aaea4ba` | Package identity, Release gates, Changes, WebKit amd64, Debian 13 amd64, Install amd64 all green; **Repository red** with the designed message — no `APT_SIGNING_KEY` in CI, so a run that could publish must be dispatched by whoever holds the key |
| `check-versions.sh` | 49 checks, 0 failures |
| `test-publish.sh` | 109 checks, 0 failures |
| `test-publish-archive.sh` | 72 checks, 0 failures |
| `security-config-check.sh` | 53 checks, 0 failures |
| ISO archive wiring / live archive | 86 and 19 checks |
| `mori-update` tests and its D-Bus suite | 113 and 341 checks (plus 46 for the deliberately broken polkit case) |
| Control file syntax | 106 fields across 28 control files |
| Package identity | 24 projects resolve |
| Secret scan | clean |
| Workflow artifacts | 3 workflows, 11 artifact steps |
| Architecture | every published index is `binary-amd64` or `binary-all`; the publisher refuses a tree containing anything else |
| Signature of the published tree | `gpg --verify dists/trixie-stable/InRelease` against the keyring the image ships: good signature from `7C0B8F5FF26DC3C84C3CC6294C3F3EC1E23C384F`; `apt-get update` against the served tree exits 0 |

## Publishing and signing

The archive is served from the orphan `archive` branch of this repository, at
`https://raw.githubusercontent.com/Morii-OS/mori-os/archive/debian`, because no object
storage exists for Mori yet; the installed system learns that URI from
`mori-archive-keyring`, so moving host is an update rather than a reinstall.

`trixie-stable` was laid out and signed with the key in the established custody home,
verified against the shipped keyring before publication, and published as archive commit
`6aa7763f9012db5eff8f7bad50348f9d126e5b96`, replacing `1.4.1`'s
`7e0370a8708583dcaf5120fef84fcaea3bf9c7a5`. That same commit carries `trixie-nightly`
forward unchanged — its indexes byte for byte and exactly the pool files its own signed
index names — so a machine still on `1.4.0~rc1` does not lose the suite it follows
because the stable channel was published. 34 package entries in the stable suite, all
present and hashing to what the signed index records, verified again after publication
against the served bytes.

The GitHub release `morios-1.4.2` is marked **stable**, not pre-release, and carries
`morios-1.4.2-SHA256SUMS.txt`. The private key was never copied into a repository, a CI
secret or an artifact; publishing is a deliberate act by whoever holds it, as documented
in `docs/APT-KEY-CUSTODY.md`.

Mori publishes no ISO of its own for 1.4.2 and links none: the packaging repository
defines no `MORI_APT_LINE`, so no image was built and no image link would resolve. A
machine installs from the published AMD64 image and then follows the archive.

## Getting it

A machine already running Mori OS — including one on `1.4.1` — updates in place:

```
sudo mori-update check      # fetches and verifies the signed index
sudo mori-update apply      # or: Software Update in Settings
```

Or with apt directly, once the machine names the stable suite:

```
sudo apt-get update
sudo apt-get dist-upgrade
```

To check the bytes rather than trust them:

```
curl -fsS -O https://github.com/Morii-OS/mori-os/releases/download/morios-1.4.2/morios-1.4.2-SHA256SUMS.txt
# fetch each path it names from https://raw.githubusercontent.com/Morii-OS/mori-os/archive/debian/
sha256sum -c morios-1.4.2-SHA256SUMS.txt
```

Mori publishes no other architecture.
