# Mori OS 1.4.3

Mori OS 1.4.3 is the third stable release of the 1.4 desktop. It is published to the same
**stable** suite under the same **stable** channel, and a machine sitting on `1.4.2` is
updated into it in place — 33 packages upgraded, nothing removed, nothing newly installed,
no reinstall, no downgrade.

**What this release is.** A login that reaches the desktop it was asked for. In 1.4.2 a
machine could finish typing its password and be left looking at a text console, or come to a
desktop whose top bar, Control Center and Settings did not answer; 1.4.3 fixes the sequence
that turns a password into a session, and then fixes what a person does next with that
session: the Control Center's own configuration page in Settings, a brightness slider that
moves the panel rather than a picture of one, the shell's marks gathered into one set of
glyphs, and text that starts at Semibold everywhere at once.

It is **not** a new major desktop and it is not `1.5`. The boot splash, the wallpaper set,
the dock's geometry and the keyring path are carried forward from 1.4.2 unchanged and are
re-verified here rather than re-claimed; the display manager's login path was changed only
where §1 says it was.

Every result below was measured in CI, in a disposable Debian 13 amd64 guest running the
published packages, or against the published bytes. **No physical machine was touched, and
none is claimed**: the developer's own laptop still runs `1.4.1` and was not read, updated,
rebooted or photographed as part of this release. All guest work happened under QEMU with
TCG (software emulation), amd64, no KVM.

## What this release is

| | |
|---|---|
| Product | Mori OS 1.4.3 — read out of the installed guest: `PRETTY_NAME="Mori OS 1.4.3 (trixie)"`, `VERSION_ID="1.4.3"`, on the first boot and again on the boot after a real `reboot` |
| Package version | `1.4.3+git20270101084524.7a1720a+ci20270101112013` for `mori-desktop`, `mori-release` and `cutefish-desktop` — the version CI built, the guest installed and the archive now serves |
| Base | Debian 13 trixie, **amd64 (x86_64) only**. No ARM architecture, script, path or package string was introduced in 1.4.3 |
| Suite / component | `trixie-stable` / `main` |
| Archive | `https://raw.githubusercontent.com/Morii-OS/mori-os/archive/debian`, branch commit `cfcebb78cfcf6ab5900f78db0707f0c437675c25`, signed index `Mori-Version: 1.4.3` |
| Release build | packaging run `53130998343`, `--ref mori/1.4.3 -f everything=true` |

### The commits this release is built from

| Component | Commit on `main` | Package version in the archive |
|---|---|---|
| mori-packaging | `7a1720a` (`mori/1.4.3`) | `1.4.3+git20270101084524.7a1720a+ci20270101112013` |
| mori-compositor | `520de0d` | `1.0~git20270101111838.520de0d-1+ci20270101112013` |
| mori-toolkit | `8b5f973` | `1.0~git20270101110107.8b5f973-1+ci20270101112013` |
| mori-core | `4e20661` | `1.0~git20270101092619.4e20661-1+ci20270101112013` |
| mori-settings | `0b31f9e` | `1.0~git20270101082929.0b31f9e-1+ci20270101112013` |
| mori-display-manager | `b6f5959` | `1.0~git20270101074137.b6f5959-1+ci20270101112013` |
| mori-icon-theme | `79ae2fc` | `1.1~git20261231202155.79ae2fc-1+ci20270101112013` |

## What changed since 1.4.2

### 1. A login becomes a desktop

This is the release's reason for existing, and it had two causes, both found in the code
before either was changed.

The first was in 1.4.2 itself: the compositor could abort during session start, and the
display manager answered that by ending the session — which is how a person got a text
console after typing a correct password.

The second was subtler and is the one that made a desktop *look* alive while nothing in it
answered. The shell asks the session bus for its names (`org.cutefish.Services`,
`org.cutefish.ControlCenter`, `org.cutefish.MenuBar`, `org.cutefish.Dock`) and retries when
it does not get them. The retry waited for the bus **socket to be open**. A socket can be
open before the daemon behind it is ready to answer name requests, so the retries all
failed inside that window, gave up, and the desktop came up with none of its names owned:
Settings would not open, the top bar was dead, and the dock did nothing, with nothing in
the log saying why.

* mori-toolkit `5ce0ccb` — `Connection::isReady()` asks `sd_bus_is_ready`, and a refusal
  says its reason in one piece. Test `ReadinessIsTheHandshakeRatherThanTheSocket`.
* mori-compositor `096e329` — the shell waits for the bus to be **ready**, not merely open,
  and retries over `kShellServiceRetryMs 500` × `kShellServiceRetryRounds 20` under log
  category `cfShellServices`.
* mori-display-manager `c406a19` — `login: wait for a slow display instead of ending the
  session that brings it`.
* mori-core `0632f5b` — `session: a compositor that dies takes its applications down too`,
  so a failed session leaves no orphaned clients to confuse the next one.
* mori-compositor `0d416ff` — a compositor that stopped displaying gives up the DRM master
  role, which is what let a second compositor start at all.

Measured in the guest, on the release build, after a password typed at the greeter from
outside the guest (QEMU scancodes, because the greeter compositor exposes no debug
interface):

```
session on vt=2, compositor pid 3092
  org.cutefish.Services        true
  org.cutefish.ControlCenter   true
  org.cutefish.MenuBar         true
  org.cutefish.Dock            true
assertion or abort lines this boot: 0
failed units: none
```

The same four names were owned again on a second login after a logout, and again on the
boot after a real `reboot` (compositor pid 1032, vt=2). The TTY is not hidden and no
cosmetic delay was added: the sequence was fixed so that the TTY is no longer what a
correct password leads to.

### 2. The Control Center is the body the reference shows, and it can be configured

The panel is drawn without the plate behind its cards, with the card grid, spacing,
proportions, colours, borders and mergers the reference sheet gives, the power row sized by
its own words and its hover a circular lens that belongs to the cell rather than something
it borrows, and the whole thing animated on the compositor's own frame loop.

* mori-compositor `6f6a228` — `control center: the built-in look is the connected body the
  reference shows`; `d100856` — the body's proportions measured, and a lens for the power
  row; `ecc4ced` — the measured ratios are divisions, and the session row says 48;
  `71c631f`, `5046e02` — the power row's fade is part of the cell, and a hover that comes
  in; `1073f09` — the cards the person keeps are the ones on the panel.

Measured by clicking the bar trigger at (838, 24) in the running session: the window count
goes 3 → 4 and a second `normal` window appears with bounds `[688, 38, 330, 616]`; a second
click closes it. The Power row's hover lens was captured with the pointer over the Restart
cell. Two cards were driven end to end through the desktop rather than through a test:

| Card | Click | What the session answered |
|---|---|---|
| Do Not Disturb | (930, 265) | `org.cutefish.Notification` property `doNotDisturb` false → true, and `Notifications/DoNotDisturb=true` written to shell.conf |
| Dark Mode | (770, 265) | `org.cutefish.Services.Appearance` `isDarkMode` true → false, and the whole desktop redrawn light |

Both were put back afterwards, and both read back as they started.

### 3. Settings has a Control Center page, and its rows are the panel's cards

`mori-settings 9e210af` adds the page; `20c1c51` names each row after the card it is. The
page lists the seventeen cards the panel can hold, in the panel's own order, each with the
switch that puts it in the Control Center or takes it out, and it does not write
`shell.conf` itself — it calls `org.cutefish.ControlCenter`'s `setCardShown`, so the panel
on the screen and the file on disk cannot disagree.

A row is greyed when the machine has nothing for it: Bluetooth and Battery ask the same
availability the rest of Settings uses, Camera and Microphone ask whether
`/var/lib/cutefish-privacy` exists, and Screen Brightness asks
`org.cutefish.Services.Brightness`'s `brightnessEnabled`, which is mori-core's answer about
a real backlight.

Measured by clicking the page in the running session and reading `shell.conf` after every
click, one row every 20 px down the page:

| y | key that changed | card |
|---|---|---|
| 187 / 207 | `ControlCenter/ShowWiFi` false, then true | Wi-Fi |
| 227 / 247 | `ControlCenter/ShowEthernet` false, then true | Ethernet |
| 267 / 287 | nothing — the row is greyed | Bluetooth, no adapter |
| 307 / 327 | `ControlCenter/ShowMedia` false, then true | Now Playing |
| 347 / 367 | `ControlCenter/ShowDarkMode` false, then true | Dark Mode |
| 387 / 407 | `ControlCenter/ShowDoNotDisturb` false, then true | Do Not Disturb |
| 427 – 527 | nothing — greyed | Camera, Microphone, Battery |
| 547 / 567 | `ControlCenter/ShowNightShift` false, then true | Night Shift |
| 587 / 607 | `ControlCenter/ShowScreenshot` false, then true | Screenshot |
| 627 / 647 | `ControlCenter/ShowRecord` false, then true | Record Screen |

The page was then asked, through the same call, to put every key back; the file ended the
pass holding `ShowCaffeine=false` and nothing else it had not held before.

Taking a card out was also followed through the shell rather than the page:
`setCardShown("caffeine", false)` wrote `ControlCenter/ShowCaffeine=false` and the Caffeine
card was gone from the panel on screen. That single change is what the reboot test carries.

### 4. A brightness slider that moves the panel

The Control Center's brightness module is mori-core's `BrightnessManager`, which reads and
writes real backlight sysfs attributes under the real sysfs root and falls back to logind's
`SetBrightness`. There is no fake slider in it and no value invented for a machine that has
no screen to dim.

**What could not be shown, and why.** The QEMU guest has no backlight device:
`/sys/class/backlight` is empty, `org.cutefish.Services.Brightness` answers
`brightnessEnabled = false` and an empty `displays()`, and reading `brightness` after
`setValue(40)` returns `-1` — the manager refusing to claim a level it has nowhere to put.
So this release does **not** show a screen getting dimmer, because no machine it was tested
on had a screen that could dim. What it does have is the seam tested against a machine that
does: mori-core `d4ff3ba` and `c3f38a6` drive `BrightnessManager` against a fake logind and
a fake sysfs tree, including the connector link being two levels up and the case where the
panel is not there at all. On real hardware with a backlight the same code path is the one
those tests exercise.

In Settings, the Screen Brightness row is greyed out on this machine for exactly that
reason, which is the truth about it rather than a control that does nothing.

### 5. One set of system glyphs, one weight of text

* mori-compositor `32b15dc`, `93c3b62`, `9971050` — the shell's marks are one grid, one
  weight, one ink; an outline that inherits its stroke stays an outline.
* mori-settings `522dec6` — the sidebar glyphs on the same grid, weight and ink;
  `3f86b65` — the marks the Control Center's rows are led by.

Text: mori-core `05f1da4` and mori-toolkit `cd3ecba` start a session at Semibold, and
mori-settings `b58438a` marks Semibold as what a session starts on in the Fonts page.

Measured in the running session, through the same D-Bus seam the Settings page uses:

```
systemFontWeight 600 → 400 → 700 → 600, each read back after it was set
services.conf:   FontWeight=600
gtk-3.0:         gtk-font-name=Inter Semi Bold 9
fc-match sans-serif            → Inter-Regular
fc-match sans-serif:weight=demibold → Inter-SemiBold
```

SF Pro is first in the fontconfig family list and is used **only if the machine already
provides it**. Apple's licence does not allow it to be redistributed, so no SF Pro file is
in any Mori package, and the fallback chain — Inter, then the system sans — is what a
machine without SF Pro actually renders, as the `fc-match` lines above show.

### 6. Application icons, applied rather than declared

The icon set from 1.4.2 (`mori-icon-theme 79ae2fc`) is carried forward unchanged and was
re-checked where it is used rather than where it is defined: the dock tiles, the launcher's
application grid, Settings' sidebar tiles and the file manager's folder and file marks were
all captured on the release build and show the Mori artwork, with no placeholder tiles
remaining in those surfaces.

## The upgrade from 1.4.2, measured

The guest this release was verified on was a machine already running 1.4.2, upgraded in
place by the release build's own packages.

| | |
|---|---|
| Packages unpacked | 33 |
| Newly installed | 0 (`Selecting previously unselected package` appears 0 times) |
| Removed | 0 |
| After the upgrade | `dpkg -C` clean; `apt-get install -f` answers `0 upgraded, 0 newly installed, 0 to remove` |
| Identity | `/usr/lib/os-release` → `PRETTY_NAME="Mori OS 1.4.3 (trixie)"`, `VERSION_ID="1.4.3"` |
| Dependency integrity | every dependency naming a Mori package is carried by the published set: `check-deps-143.sh` over the release build's debs answers `33 binary packages, 76 distinct Mori dependencies and conflicts`, `every Mori-named dependency is carried by this set or by a package the set depends on`, exit 0 |
| Version consistency | `debian/ci/check-versions.sh` → 49 passed, 0 failed |

Then, from that same installed machine, against the archive this release publishes:

```
$ apt-get update            # sources pointed at the published tree
Hit:1 http://…/debian trixie-stable InRelease
Reading package lists...
apt-get update rc=0                      # the signed index verified against the image's own keyring
$ apt-cache policy cutefish-desktop
  Installed: 1.4.3+git20270101084524.7a1720a+ci20270101112013
  Candidate: 1.4.3+git20270101084524.7a1720a+ci20270101112013
$ apt-get download cutefish-toolkit
  cutefish-toolkit_1.0~git20270101110107.8b5f973-1+ci20270101112013_amd64.deb
  sha256 67ffa0387dd4f65f686b45eec9b0b806dcee32dc3d6183847802a3edc186d2f1   # identical to the pool file
```

The machine's own `/etc/apt/sources.list.d/mori-os.sources` was backed up before that test
and put back afterwards; the guest ends the run pointing at the archive the image ships.

## Repeated login, logout, reboot and cold start

| Scenario | Result |
|---|---|
| Greeter login, typed from outside the guest | session on vt=2, all four shell names owned |
| Logout → greeter → login again | second session reached the desktop, names owned again |
| `reboot`, then login at the greeter | boot reported `Mori OS 1.4.3`, 0 assertion/abort lines, no failed units, greeter on tty1, typed login gave compositor pid 1032 on vt=2 with all four names owned |
| Configuration across that reboot | `shell.conf` **identical** to the file saved before the reboot, including `ControlCenter/ShowCaffeine=false` |
| The panel on the rebooted boot | clicking the bar trigger takes the window count 3 → 4 and adds a `normal` window; the Caffeine card is still absent, as it was left |
| Cold start | the upgraded disk was powered on as a new QEMU process with no restored state and came up at the greeter: `caps143release/boot-facts.png` (13:37:35Z) and `greeter-waiting.png` (13:37:37Z) show the Mori Bloom greeter asking for a password on tty1, while `out/run-journey.log` for that same boot reads `PRETTY_NAME="Mori OS 1.4.3 (trixie)"`, compositor `1.0~git20270101111838.520de0d-1+ci20270101112013` and toolkit `1.0~git20270101110107.8b5f973-1+ci20270101112013`. That cold-boot path was walked five times on this disk between 12:36Z and 13:37Z (`caps143release-partial1..4`, then `caps143release`), and the successful one went on to the desktop |

No new `cutefish-compositor` coredump was written on the rebooted boot: every core file
listed by that boot carries a timestamp from an earlier boot, and the journal for this boot
contains no assertion or abort line.

## Tests and gates

| Gate | Result |
|---|---|
| Release build | packaging run `53130998343`: Release gates, Package identity, Changes, WebKit amd64, Debian 13 amd64, Install amd64 — all success |
| Repository job | failed on the missing `APT_SIGNING_KEY` secret, as in 1.4.2; Publish skipped. The archive in this release was signed on the release host with the archive key, which is the same key the image's keyring names |
| Unit and scenario suites | built and run by CI on every component merged for 1.4.3, including mori-settings' 30 scenario suites — among them `controlcenter_test.cpp`, which clicks each row and asserts the panel is told once about exactly that card, and `fonts_test.cpp`, which opens the weight control, chooses Bold and asserts the appearance service holds 700 |
| Package integrity | 33 binary packages, all present in the pool and hashing to what the signed index records; every Mori-named dependency carried |

## Publishing and signing

| | |
|---|---|
| Archive branch commit | `cfcebb78cfcf6ab5900f78db0707f0c437675c25` (previous 1.4.2 head `6aa7763f9012db5eff8f7bad50348f9d126e5b96`) |
| Signing | archive key `97CAE3EB68F8D844`, signing key `4C3F3EC1E23C384F`, valid until 2027-12-27 |
| Signed index | `InRelease` and `Release.gpg` both verify; `Origin`/`Label` `Mori OS`, `Suite`/`Codename` `trixie-stable`, `Architectures` `amd64`, `Components` `main`, `Mori-Version` `1.4.3` |
| Carried forward | `trixie-nightly` carried byte for byte, so publishing the stable channel does not remove a channel another machine follows |
| Checksums | `morios-1.4.3-SHA256SUMS.txt`: 122 files. Every one of those 122 paths was then fetched from `https://raw.githubusercontent.com/Morii-OS/mori-os/archive/debian/` and hashed: 122 matched, 0 mismatched |

## Not seen, and not claimed

* **No physical hardware.** Everything above is QEMU/TCG amd64. The brightness path in
  particular cannot be exercised there, as described above, and no claim about a real
  panel dimming is made.
* **Bluetooth, camera, microphone and battery controls** were not toggled, because the
  guest has no adapter, no privacy service and no battery; their rows are greyed and the
  pass recorded that they changed nothing.
* **Screen-reader and high-contrast behaviour** was not tested.
* **A 1.4.1 machine upgrading straight to 1.4.3** was not run; the measured path is
  1.4.2 → 1.4.3. A 1.4.1 machine still gets 1.4.2 and then 1.4.3 from the same suite.
* **The nightly channel** was published forward unchanged and was not re-verified beyond
  its index hashing to what its own signature records.

## Getting it

A machine already on Mori OS 1.4.2:

```
sudo apt-get update
sudo apt-get dist-upgrade
```

A machine on 1.4.1 updates to 1.4.2 first; both are in the same suite.

The archive an installed system reads is

```
URIs: https://raw.githubusercontent.com/Morii-OS/mori-os/archive/debian
Suites: trixie-stable
Components: main
Architectures: amd64
```

and that URI arrives from the `mori-archive-keyring` package rather than from the image, so
moving the archive is an update rather than a reinstall.

To verify the published files yourself:

```
curl -fsS -O https://github.com/Morii-OS/mori-os/releases/download/morios-1.4.3/morios-1.4.3-SHA256SUMS.txt
# fetch each path it names from https://raw.githubusercontent.com/Morii-OS/mori-os/archive/debian/
sha256sum -c morios-1.4.3-SHA256SUMS.txt
```
