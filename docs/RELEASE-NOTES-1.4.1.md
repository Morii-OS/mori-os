# Mori OS 1.4.1

Mori OS 1.4.1 is the stable release of the 1.4 desktop. It carries everything
`1.4.0~rc1` carried, and it fixes the things the candidate was still wrong about: the
menu bar's own numbers, the dock's container, the boot splash, the login keyring's
session bus, the icon tiles and the pointer shapes, and the wallpaper set. It is
published to a **stable** suite under a **stable** channel, and a machine sitting on
`1.4.0~rc1` is updated into it in place — no reinstall, no downgrade, no removed
package.

**This is a release, and it is written as one.** `1.4.1` sorts above the
`1.4.0~rc1` a candidate left behind, so the ordering alone makes it the newer thing on
a machine that already has the candidate. Every result below was measured in CI, in a
disposable Debian 13 guest running the published packages, or against the published
bytes. **No physical machine was touched, and none is claimed**: the developer's own
laptop still runs `1.4.0~rc1` and was not read, updated or rebooted as part of this
release. Where a virtual machine cannot decide something, that is said instead of
inferred.

## What this release is

| | |
|---|---|
| Product | Mori OS 1.4.1 — `VERSION_ID="1.4.1"`, read out of the installed release package (`/usr/lib/os-release` says `Mori OS 1.4.1 (trixie)`) |
| Package version | `1.4.1+git20261231090413.81920d5+ci20261231090611` — the version CI built and the guest installed, not the number in a recipe |
| Base | Debian 13 trixie, **amd64 (x86_64) only**. No ARM architecture, script, path or package string was introduced in 1.4.1 |
| Suite / component | `trixie-stable` / `main` |
| Channel | `stable`. The channel is derived from the suite a machine's apt source names; `mori-update channels` in the upgraded guest answered `stable` and `trixie-stable` |
| Release identity | stamped into `dists/trixie-stable/Release` **before** signing: `Mori-Version: 1.4.1`, `Mori-Channel: stable`, `Mori-Release-Date: 2026-12-31`, notes link `https://github.com/Morii-OS/mori-os/releases/tag/morios-1.4.1` |
| Signing key | primary `7B5704606FCE451848A2787197CAE3EB68F8D844`, signer `7C0B8F5FF26DC3C84C3CC6294C3F3EC1E23C384F`. The private key stays in the established custody home; it appears in no repository, no CI secret and no artifact |
| 1.2.0 / 1.3.0 / 1.4.0-rc1 | untouched. Their releases, tags and assets are exactly as they were; no tag was moved, no history rewritten, nothing force-pushed to a source branch |
| Update path | `1.4.0-rc1` → `1.4.1` over the signed archive, by Software Update or by `apt` on a terminal. Measured in the guest below |

## What changed since 1.4.0~rc1

18 commits across eight repositories. Each line is the commit, not a plan.

### 1. The menu bar's shape is three settings that reach the bar that is drawing

`mori-compositor` `5b3e4b8` made corner radius, height and icon gap settings of their
own rather than numbers the bar was built with; `d76d6fa` fixed the leading cell so it
takes the gap the bar is drawing rather than the one it was constructed with.
`mori-settings` `f07634a` put height and icon gap on the page that already owned the
radius, and `86c922e` fixed a row test that accepted a decimal where a pixel was meant.
`mori-toolkit` `5952cb4` let a menu be told how round its corners are, so a taller bar
opens menus that match it.

In the guest, over the bar's own D-Bus interface: `setCornerRadius 0` then `20`,
`setHeight 24` then `48`, `setIconGap 6` then `24`, each answered and each written to
`shell.conf` as `MenuBar/CornerRadius`, `MenuBar/Height`, `MenuBar/IconGap`, and the
frames at those marks show the bar at each number. The radius is applied to both ends
of the band, the contents stay centred when the height changes, and the gap changes the
space on both sides of each icon rather than only the left.

### 2. The indicators are the bar's own table, and every name in it works

The installed bar ships ten controls — `network`, `sound`, `battery`, `bluetooth`,
`clock`, `notifications`, `status`, `network-speed`, `brightness`, `theme` — with
`wifi` kept as an alias of `network` so an older Settings still turns the right thing
off, and each one has its own `MenuBar/Show…` key. In the guest each name was turned
off and on over `org.cutefish.MenuBar.setControlShown` and `shell.conf` recorded the
answer for its key. A control whose default is already the requested value is not
rewritten, because the bar returns before writing when nothing changed: that is why
`network-speed` and `brightness` read `<unset>` after being asked to hide.

What a person uses is the bar itself: right-click an indicator, choose Remove
(`menu_bar_window.cpp:650`).

### 3. The dock grows out of the icons, not past them

`mori-compositor` `40dd618`. The container's extra height is split equally above and
below the icon row (`src/shell/dock/dock_metrics.h:95-128`), so a slider that thickens
the dock moves both edges away from a fixed centre and the icons stay centred in what
is drawn. `tests/shell/dock_test.cpp:968,998,1013,1143,1219` assert the symmetry, the
centre and the full range. Measured on pixels in the guest: at `BackgroundSize 40` the
panel spans rows 692..764 and at `100` it spans 666..761, with the icon row moving from
698..747 to 692..740 — the panel grew upwards and downwards, the icons did not drift,
and no top-only padding was involved.

### 4. The boot splash is the mark alone

`mori-boot-theme` `253fff8`: the mark alone, one third the size of the earlier art,
centred and upright, on pure black, for 4.6 s, with no progress bar, no percentage and
no watermark. `mori-display-manager` `eec0f2d` asks Plymouth to finish with a deadline
instead of for as long as it likes, and `8af8baa` asks which Plymouth the system
actually has; the splash therefore cannot hold the greeter.

Cold-booted on two display devices in the same guest and filmed from the host: the VT
went black at 11:30:19.9, the mark animated continuously from 11:30:20.3 to
11:30:22.7, and the final frame — identical from 11:30:22.7 until Plymouth was quit at
11:30:54.3 — is a 192×192 mark box at (416,288) of a 1024×768 screen. **The brightest
pixel outside that box is 0**, which is the measurement that says there is no progress
bar and no percentage anywhere on the screen. The lit bounding box is centred to
(95.5, 95.5) of 192, and the rendered mark against the shipped `logo.png` scaled to the
same size differs by a mean of 1.26 out of 255 — the approved geometry, redrawn by the
theme rather than altered by it. The greeter appeared at 11:31:11.3, after
`plymouth-quit-wait` finished at 11:30:54.33, so the splash did not delay login.

One finding belongs here rather than in the feature list: **the splash is invisible on
a boot whose kernel console is a serial port.** Plymouth's own debug log says
`create_dev: serial consoles detected, managing them with details forced` and then
loads its built-in `details` theme, so no theme art is ever drawn. That is why earlier
captures of this release showed black. The validation guest was switched to
`console=tty0` (with `serial-getty@ttyS0` enabled so the console kept working) and the
splash appeared on both devices. Nothing in the product was changed for this, because
nothing in the product was wrong.

### 5. A session that was given a password keeps it, and unlocks its keyring

`mori-display-manager` `4f02c4b` gives the session the directory and the bus a keyring
needs; `mori-packaging` `da8b117` does the same on the package side.

Measured on a disk that had autologin removed, so the machine came up at its own login
screen and stayed there: `create_session` → PAM asked `Password:` → answered →
`success: PAM authenticated mori` → `start_session(mori-wayland)` → `success: the
session was accepted`, and the journal then read `gkr-pam: stashed password to try
later in open session`, `Started gnome-keyring-daemon.service`,
`GNOME_KEYRING_CONTROL=/run/user/1000/keyring` and **`gkr-pam: unlocked login keyring`**
at 12:13:59. `~/.local/share/keyrings/` went from empty to `login.keyring` and
`user.keystore`.

Two things that had been reported against this release turned out to be measurements
made wrongly, and are recorded here as such:

* The keyring failures on the earlier pass came from `/etc/cutefish-dm.conf` on that
  disk, whose first line says it was written by `scripts/vm/enable-autologin.sh` on the
  disposable validation VM. Autologin hands the session no password to unlock a keyring
  with. The product default is a greeter that asks.
* `secret-tool store` "hanging" was partly the tool reading its own `Password:` prompt
  from standard input, which the harness had left attached to the serial console. With
  the secret piped it no longer waits on stdin — but it still does not return, for the
  separate reason given below, so this only corrects the diagnosis, not the outcome.

### 6. The icon theme and the pointer

`mori-icon-theme` `021bcac3` gave the application tiles one silhouette, one light and
one colour rule; `ee5cbdf6` answered the X11 cursor names the theme had left unanswered.
In the installed system: 3050 icon files, themes `Adwaita`, `Cutefish`, `default`,
`hicolor`, `Mori`, `Mori-dark`, sizes 16, 20, 22, 24, 32 plus scalable and symbolic
directories, and 835 symbolic SVGs. The pointer theme holds 100 shapes and 200 files
across the two tones, `Mori` and `Mori-dark`, chosen independently of the colour scheme.

### 7. The wallpapers

`mori-wallpapers` `05d21ab` added an orbit and the fold at the size that divides the
frame. The installed package carries 24 wallpapers — 12 concepts, each drawn once for
light and once for dark — every one of them 3840×2160, with `wallpapers.json` installed
beside them. The desktop switched between the pair when the colour scheme changed.

### 8. Publishing a suite keeps the suites already published

`mori-packaging` `26afab4`. `debian/publish-archive.sh` force-replaces the orphan
`archive` branch, which is generated output and carries no history, but it now carries
the suites it is not publishing forward from the branch it is about to replace, so a
machine following `trixie-nightly` does not lose its channel because `trixie-stable`
was published. `--replace-all` drops them and says so. `test-publish-archive.sh` is 72
checks and covers it.

`6f8d2f7` is the version identity: `1.4.1`, checked by `check-versions.sh` (49 checks)
against every place a version is written. `cecbb62` separated a release's suite from a
machine's suite, which is the question the updater answers.

## The upgrade from 1.4.0~rc1, measured

In the disposable guest, which held a real `1.4.0~rc1` installation:

```
candidate      1.4.1+git20261231090413.81920d5+ci20261231090611
mori-update channels   stable / trixie-stable
mori-update verify     exit 0   key 97CAE3EB68F8D844, signed by 7C0B8F5F…384F
apt-get dist-upgrade   26 upgraded, 0 newly installed, 0 removed
                       no Essential or Required package removed
mori-update apply --yes  history record 20261231T095655Z-a06f
/etc/os-release        PRETTY_NAME="Mori OS 1.4.1 (trixie)"  VERSION_ID="1.4.1"
mori-update status     up to date
dpkg --audit           empty
```

Nothing was downgraded, no configuration file was lost, the keyring package kept the
suites it had been given, and the updater's own history names the signing key. The
updater refuses a tree whose metadata it cannot verify: `install-check.sh` asserts that
an installed `mori-update` rejects an unsigned index, and the repository job in CI goes
red rather than publishing unsigned metadata.

## The desktop, as it was actually seen

The guest is a disposable Debian 13 amd64 machine (QEMU/TCG, no KVM, two emulated
display devices) running the published packages: `cutefish-compositor
1.0~git20261231075211.b975fb7`, `cutefish-dm …f5170db`, `mori-desktop
1.4.1+git…81920d5+ci20261231090611`, `mori-icon-theme 1.1~git…005249c`,
`mori-plymouth-theme 1.0~git…d4bab5a`, `mori-wallpapers 1.1~git…953b056`,
`mori-update 8+git…81920d5`.

Seen and kept as frames, or as the running service's own answers: the login screen
asking for a password; the session after a password login, with the bar carrying the
Bloom and the focused application's titles, the indicators and the clock, and the dock
with nine icons and the trash; the bar at each of the three shape settings; the dock at
container 40 and at 100; a window moved, minimised and restored; the 12 installed
concepts with the light and dark pair of the chosen one on screen; the icon and pointer
themes as installed; the 24 wallpapers; the session after a full power-off and cold boot,
holding `Height=48 CornerRadius=20 IconGap=24 BackgroundSize=100 EdgeSpacing=2
IconSize=64 IconSpacing=20 CursorTheme=Mori DarkMode=false WallpaperConcept=bloom-drift`
exactly as it was left.

Not seen, and not claimed:

* **The menu bar under a cursor.** The compositor accepts injected motion and buttons
  through its root-owned gate and answers true, and its `Key()` method takes evdev codes,
  but in this environment no click on the bar's cells raised a panel — at nine positions
  across its right-hand end, on the dock, or at its left end — and neither an injected
  `Super+L` nor the password typed with injected keys dismissed the lock surface. What
  happened instead is visible in the frames: **the guest blanks and locks while idle**, so
  the clicks landed on the lock screen, which is the correct answer to a click and no
  answer at all about the menu bar. The Control Center's contents are therefore evidenced
  by the shell's own tests (`tests/shell/controlcenter_test.cpp`,
  `tests/shell/menubar_view_test.cpp`) and by the window list, not by a screenshot of it
  open.
* **The lock screen itself, which is fine.** When the lock surface was up it drew a real
  lock screen: the wallpaper, "Thu Dec 31", a large clock, the Bloom, the account avatar
  and an "Enter Password" field with a blinking caret. `loginctl lock-session` takes
  logind's `LockedHint` to yes and `loginctl unlock-session` returns it to no, and the
  desktop's windows are listed again afterwards. What was **not** exercised is the path
  from a password typed into that field back to the desktop, because injected keys did not
  reach it and typing the credential into a transcript was not done.
* **A Secret Service store.** The login keyring unlocks at password login, and
  `gnome-keyring-daemon` — the owner of `org.freedesktop.secrets` in that session — lists
  both `/collection/session` and `/collection/login`. But `secret-tool store` does not
  return even with its secret piped: the journal records, each time,
  `gcr-prompter: Gcr: couldn't find the callback for prompting operation
  /org/gnome/keyring/Prompt/pN`, which is the service asking for a prompt this session has
  no way to show. Mori's own prompter (`org.cutefish.SecretAgent`) serves NetworkManager
  secrets, not the keyring's. So "login unlocks the keyring" is measured; "an application
  can store a credential in it without a prompt" is not, and is named here as the open
  piece rather than glossed.
* **Polkit's interactive prompt as a person sees it.** `polkitd` is active with 199
  actions and `pkexec` works, and an unprivileged `timedatectl set-ntp true` was
  refused with `Interactive authentication required` — which is the correct refusal —
  but the authentication dialog itself was not completed on screen.
* **The Software Update page as a person sees it.** The updater behind it is a root
  service, and the whole `1.4.0~rc1` → `1.4.1` path was run against it from the command
  line — channel, verification, upgrade, history, `os-release`. The Settings page that
  drives that service needs the pointer, and the pointer is the one thing this
  environment does not deliver to the desktop, so the page itself was not opened.
* Anything that needs a physical panel, a touchpad, a battery, Wi-Fi hardware,
  hibernation, or a person's own machine.

## Tests and gates

| What | Result |
|---|---|
| `mori-compositor` shell tests | pass, including the dock symmetry and centre assertions and the menu-bar settings assertions |
| `mori-display-manager` tests | 8/8, including that the splash is asked with a deadline |
| `mori-packaging` `check-versions.sh` | 49 checks, 0 failures |
| `mori-packaging` `test-publish.sh` | 110 nightly, 108 stable, 110 prerelease, 0 failures |
| `mori-packaging` `security-config-check.sh` | 53 checks, 0 failures |
| `mori-packaging` `test-publish-archive.sh` | 72 checks, 0 failures |
| CI run 52936329636 on `81920d5` | Package identity, Release gates, Changes, WebKit amd64, Debian 13 amd64, Install amd64 all green; **Repository red** with the designed message — no `APT_SIGNING_KEY` in CI, so a run that could publish must be dispatched by whoever holds the key |
| Signature of the published tree | `gpg --verify dists/trixie-stable/InRelease` against the keyring the image ships: good signature from the Mori signing key |

## Publishing and signing

The archive is served from the orphan `archive` branch of this repository, at
`https://raw.githubusercontent.com/Morii-OS/mori-os/archive/debian`, because no object
storage exists for Mori yet; the installed system learns that URI from
`mori-archive-keyring`, so moving host is an update rather than a reinstall. The
`trixie-stable` tree was laid out and signed with the key in the established custody
home, verified against the shipped keyring before publication, and published with the
other suites carried forward. The GitHub release `morios-1.4.1` is marked **stable**,
not pre-release, and carries the archive's `SHA256SUMS`.

The private key was never copied into a repository, a CI secret or an artifact. CI has
no signing key and says so; publishing is a deliberate act by whoever holds it, which
is the arrangement documented in `docs/APT-KEY-CUSTODY.md` and in both earlier release
notes.

## Getting it

A machine already running Mori OS — including one on `1.4.0~rc1` — updates in place:

```
sudo mori-update check      # fetches and verifies the signed index
sudo mori-update apply      # or: Software Update in Settings
```

Or with apt directly, once the machine names the stable suite:

```
sudo apt-get update
sudo apt-get dist-upgrade
```

A machine installing from scratch still starts from the published AMD64 image and then
follows the archive. Mori publishes no other architecture, and 1.4.1 ships no image of
its own.
