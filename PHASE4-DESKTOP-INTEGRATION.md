# Phase 4 — desktop integration

What connects Mori's components into one session, what Debian still supplies, and what of it was
observed running rather than merely installed. Everything below is from the validation image
`mori-os-validation.iso` (SHA-256 `95b7d091c1bfc3bb56c393c302ccdaf6eafafe65b00636e72b65470c50320d8c`,
1 667 891 200 bytes, build `20261226180943`) and the system installed from it into a disposable VM disk.
The run-by-run evidence is in `PHASE4-VM-VALIDATION.md`; the package inventory is in
`PHASE4-PACKAGING-INDEPENDENCE.md`.

## 1. What the integration chain is, and who owns each link

Pressing the power key, or typing a password at the greeter, crosses eight links. "Mori's" below means a
source repository in `github.com/Morii-OS` built by Mori's CI (`logs/pr-*-*.tsv` and the
`built_by_mori` column of `package-manifest.tsv`); "Debian's" means it came from the archive.

| # | Link | Provided by | Evidence it ran |
|---|---|---|---|
| 1 | firmware -> bootloader | UEFI `OVMF`, GRUB installed by the installer | `grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=debian --recheck --force-extra-removable` recorded in the installed system's `/var/log/installer/cutefish-installer.log`; ESP holds `debian/BOOTX64.EFI`, `grubx64.efi`, `mmx64.efi`, `fbx64.efi`, `BOOTX64.CSV` and `EFI/BOOT/BOOTX64.EFI` |
| 2 | bootloader -> kernel | Debian kernel `6.12.122+deb13-amd64`, initramfs rebuilt by the installer (`chroot update-initramfs -u -k all`) | installed system booted from disk four times; `/proc/cmdline` after the harness edit carries `console=ttyS0` |
| 3 | kernel -> display manager | **Mori's** `mori-display-manager`, binary package `cutefish-dm` | systemd reports `display manager: active / alias`; autologin reached the session on the installed disk |
| 4 | display manager -> session | session entries `/usr/share/wayland-sessions/mori-wayland.desktop` and `.../cutefish-wayland.desktop`, shipped from the `mori-core` tree (`session/mori-wayland.desktop`, `session/cutefish-wayland.desktop`) | read directly out of the image with `scripts/iso/read-from-iso.sh`: both say `Name=Mori OS (Wayland)`, `Comment=Mori OS desktop session`, `DesktopNames=Mori;Cutefish;`; `cutefish-wayland.desktop` additionally has `NoDisplay=true`, so the greeter lists one Mori entry |
| 5 | session launcher -> compositor | `/usr/bin/cutefish-wayland-session`, `TryExec=/usr/bin/cutefish-compositor`; compositor from `mori-compositor` (`cutefish-compositor`) | journey `login` passes on the compositor's socket, pid and display name; journey `window-management` passes only when a real window manager answers (the negative control proves it: with the shim removed that journey goes `blocked`) |
| 6 | compositor -> shell | there is **no separate shell binary in this image**: the desktop shell (panel, launcher, window chrome) is the compositor process itself, built from `mori-compositor` (`cutefish-compositor`), on top of `cutefish-toolkit`, `cutefish-framework`, `mori-qt-plugins`, `mori-icon-theme`, `mori-wallpapers`. Verified by searching the image's 59 151 paths: no `cutefish-shell`, `cutefish-panel` or `cutefish-launcher` executable exists | launcher and desktop-settings journeys; `mori-icon-theme`, `mori-qt-plugins`, `mori-wallpapers` in `package-manifest.tsv` (`built_by_mori=yes`) |
| 7 | shell -> applications | `cutefish-calculator`, `-calendar`, `-clock`, `-disk-utility`, `-filemanager`, `-preview`, `-settings`, `-system-monitor`, `-terminal`, `-text-editor`, `-video-player`, `cutefish-computer-use` | journey `launch-app` starts and reaps one of them; `files` performs a write/read round trip as `mori` under `/home/mori` |
| 8 | applications -> platform | `xdg-desktop-portal-cutefish` | installed system carries it alongside the six `mori-*` and seventeen `cutefish-*` packages |

## 2. The session's own identity

Two facts about link 4 are worth stating precisely, because they are the ones a reviewer checks and the
ones most easily got wrong:

- **`/etc/os-release` inside the image is a symlink, and it resolves to Mori.** Read off the medium with
  `scripts/iso/read-from-iso.sh`: `/etc/os-release -> /usr/lib/os-release`, and that file is
  `ID=mori`, `NAME="Mori OS"`, `VERSION_ID="1.1"`, `PRETTY_NAME="Mori OS 1.1 (trixie)"`,
  `ID_LIKE=debian` (`/data/mori-p4/logs/image2-etc-os-release-fixed.log`). The file `mori-release` moved
  aside is still in the image as `/etc/os-release.debian` (`ID=debian`,
  `BUILD_ID=20261226T181213Z`). On the superseded image the same reader reports `/etc/os-release` as a
  **regular file** saying `ID=debian` (`/data/mori-p4/logs/image1-os-release-read.log`) - which is the
  defect the rebuild was for, and the reason this tool resolves links inside the tree instead of with `cat`.
  Journey `boot` asserts the same thing on the running installed system (`os-release ID: mori` in
  `mori-inst3-20261226T210228Z-36631.out`), and it is what `mori-files#1` ("Recognise `ID=mori` as this
  desktop's own system") and `mori-packaging#1` ("Release the system as Mori OS in os-release") are about.
  The installed system has **no `/etc/mori-release` file**, so the release story is incomplete even though
  `ID=mori` is right; the getty banner still reads `Debian GNU/Linux 13 mori-vm`.
- **Session branding reached the image through merged pull requests, not through the open ones.** The
  `Name=`/`Comment=` lines came from `mori-core#6` and `mori-core#7` (merged 2026-12-26 12:51 UTC), which
  is why the older open pull request `mori-core#1` was closed as content-superseded in this cycle
  (`PR-TRIAGE.md` §5.4). The branding of the *display manager* itself - greeter text, not the session
  entry - is still open work in `mori-compositor#1`, `mori-installer#1`, `mori-settings#1`.

## 3. Autologin and the greeter, as measured

`mori-display-manager` reads its configuration in `dm::Config::load`
(`src/daemon/config.cpp:13-45`) from `/etc/cutefish-dm.conf`, and starts a session without a person when
asked (`Daemon::startAutologin`, `src/daemon/daemon.cpp:186-205`). Both were used as test fixtures, not
as defaults:

- The image's own configuration was found to be inert first: an `/etc/sddm.conf`-style file left in place
  does nothing, because the DM is not sddm. `scripts/vm/enable-autologin.sh` writes the file the DM
  actually reads (`/etc/cutefish-dm.conf`) and the installed system then reached the session on its own,
  which is what made the 12 journeys runnable without a console password.
- Autologin is a **test harness convenience in this phase**. It is not enabled in the shipped image and
  it is not proposed as a default: an installer that logs a person in without asking is a security
  regression, and `PHASE4-INSTALLER.md` records the installer's own polkit question
  (`daemon/org.cutefish.installer.policy:9,15`, `allow_active=yes`) as an open review item for the same
  reason.

## 4. What the journeys prove about integration, and what they do not

Gate D is 14 journeys. Twelve of them are the session sequence runnable inside a guest; the two power
journeys are separate, because a machine cannot report its own power-off.

| System | Sequence result | What was blocked, and why |
|---|---|---|
| installed on disk (`mori-inst3`) | **11 ok, 0 fail, 1 blocked** | `workspaces` blocked: the compositor exposes no virtual-desktop interface on this image, so the journey refuses to guess |
| live session of the same image (`mori-live5`) | **11 ok, 0 fail, 1 blocked** | same |
| live session with a deliberately weakened setup (negative control) | **10 ok, 0 fail, 2 blocked** | `window-management` goes to `blocked` when nothing answers as a window manager: the sequence detects a missing shell rather than reporting success |

The 12 journeys as they ran: `boot`, `login`, `launcher`, `launch-app`, `window-management`,
`workspaces` (blocked), `network`, `audio`, `files`, `desktop-settings`, `package-install`, `logout`.

Restart and shutdown were measured separately on the installed system: `restart=ok`, `shutdown=ok`, each
after a first run that failed for a reason recorded in `PHASE4-VM-VALIDATION.md` §11 - a power journey is
only believed when the VM is observed to be off afterwards, and the first shutdown attempt was not.

## 5. Integration gaps that are real

| Gap | Where it shows | Status |
|---|---|---|
| No `/etc/mori-release`; getty banner says Debian | installed system, live session | open, `mori-packaging#1` |
| Virtual desktops unreachable from the session | journey `workspaces`, both systems | blocked, not failed: the interface is not on the image |
| Bootloader identity is Debian's (`--bootloader-id=debian`) | installed ESP | a string in Mori's own code, `mori-installer` `daemon/installjob.cpp:499`; deliberately not patched here because it changes what existing installations boot from and needs its own install run |
| Kernel command line of the installed system has no `console=` | installed system, first boot | the harness adds `console=ttyS0` to observe a guest; shipping a serial console by default is a product decision, recorded in `PHASE4-INSTALLER.md` |
| No `sshd` on the installed system | `systemctl status sshd` -> not-found, not installed | intended for a desktop image; it is why every guest measurement went through the serial console and the share, and why `scripts/vm/guest-run.sh` exists at all |
| Failed units 0, system state `running` | installed system | measured, listed in `PHASE4-VM-VALIDATION.md` §9.4 |

## 6. Not tested

No claim is made here about anything not in the table above. Specifically **not tested in Phase 4**:
multi-monitor layouts, HiDPI scaling, session restore after an unclean shutdown, `workspaces` (blocked
above), the greeter's own visual branding on the installed system (autologin bypasses it), nested
virtualisation inside the VM, arm64 (the CI job that would have covered it never produced a package),
and any upgrade path from an existing Cutefish installation.
