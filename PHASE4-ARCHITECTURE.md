# Phase 4 — Architecture

Written at the start of the phase, then kept current by the work rather than by intention.
Where this document states a number, that number was measured on the machine doing the
build; where it states a limitation, the limitation was hit before it was written down.

## 1. What Mori OS is made of

Mori OS is a Debian 13 (trixie) system whose desktop, session, applications and artwork are
built by this organisation from the sources in `Morii-OS/*`, installed from an archive Mori
builds and signs, and delivered as a live image that can be installed.

There are 29 repositories. Their roles, and the layer each belongs to:

| layer | repositories | what it is responsible for |
| --- | --- | --- |
| identity | `mori-os`, `mori-packaging` | the documents, the version policy, the archive, the image |
| foundation | `mori-toolkit` | the UI toolkit and the design tokens; everything visual depends on it |
| | `mori-framework` | D-Bus service clients and system integration libraries |
| | `mori-core` | the session manager, the settings service, the power and appearance services |
| | `mori-qt-plugins` | Qt platform, style and imageformat plugins |
| surface | `mori-compositor` | the Wayland compositor **and the shell** — see §3 |
| | `mori-display-manager` | the greeter, autologin, session selection |
| | `mori-boot-theme` | Plymouth and GRUB artwork |
| | `mori-icon-theme`, `mori-wallpapers` | artwork |
| applications | `mori-files`, `mori-terminal`, `mori-settings`, `mori-system-monitor`, `mori-disk-utility`, `mori-clock`, `mori-text-editor`, `mori-video-player`, `mori-calendar`, `mori-calculator`, `mori-preview`, `mori-installer`, `mori-computer-use` | what a person opens |
| interfaces | `mori-xdg-desktop-portal`, `mori-ghostty-vt`, `mori-webkit`, `mori-npm-packages`, `mori-games` | portal backend, terminal emulator, web engine, auxiliary |

`project-map` at the root of `mori-packaging` is the only place the upstream project name and
the Mori repository name are paired, and `debian/project-source.sh` is the only way anything
outside `build.sh` reads that pair.

## 2. How a package gets built

`debian/build.sh` walks `versions` in dependency order. For each project it resolves the
source through `project-source.sh`, checks out the pinned commit, copies `debian/<project>/`
over the tree, and runs `dpkg-buildpackage`. Nothing is fetched from a host Mori does not
own; `identity-scan.sh` fails the build if a fetch path ever names one.

Versions are snapshots: `1.0~git<UTC timestamp>.<commit>-1+ci<build id>`. The tilde is
deliberate — a snapshot sorts *before* the release it leads up to. That single choice is the
reason the package rename in §5 needed a version bump rather than a name swap, and it is
documented at `PACKAGE_IDENTITY_MIGRATION.md` §5 rather than discovered during a broken
upgrade.

`--skip cutefish-webkit` is used for the validation archive. Nothing `Depends:` on
`cutefish-webkit` — verified by reading every `debian/*/debian/control` in the tree, the only
mention of that package outside its own stanza is in its own `Package:` line — and it takes
hours to build. Skipping it is a decision about this validation image, not a deletion; see
`PHASE4-ISO-BUILD.md`.

## 3. The shell is the compositor

There is no separate shell repository, and the architecture document that implied one was
wrong. `mori-compositor/src/shell/` implements the menu bar, the dock, the overview and the
power actions; `src/backend/` holds `drm`, `headless`, `input` and `session`. A person
logging in runs one process that is both compositor and shell, which is why the greeter is
the same binary started with `--login` rather than a second program.

That collapses a milestone: "integrate the shell" and "integrate the compositor" are the same
piece of work here, and the surface it presents to `mori-display-manager` is a Wayland socket
plus two D-Bus names.

## 4. What this phase runs on, measured

Recorded because the plan depends on it and because a claim about booting an image is only
worth as much as the machine that booted it.

| property | value | how it was established |
| --- | --- | --- |
| vCPU | 4 | `nproc` |
| memory | 7935 MB | `/proc/meminfo` |
| free disk | ≈22 GB on a 30 GB overlay | `df -h /data` |
| host | Ubuntu 22.04.5 (jammy), kernel 5.10.134 lifsea8 | `lsb_release`, `uname -a` |
| git | 2.34.1 | `git --version` — the version with the sparse-checkout defect, §6 |
| `/dev/kvm` | **absent** | `grep -c '(vmx\|svm)' /proc/cpuinfo` → `0`, `hypervisor` flag present |
| loop devices | **unusable** | `losetup -f --show FILE` → `failed to set up loop device: No such file or directory`; `modprobe loop` → `Module loop not found` |
| nested virtualisation | **unavailable** | this environment is itself a guest with no exposed virtualisation extension |
| QEMU | `1:6.2+dfsg-2ubuntu6.32`, with `virtio-vga`, `virtio-vga-gl`, `virtio-gpu-gl-pci`, `ramfb`; displays `none gtk sdl egl-headless curses spice-app`; `libvirglrenderer.so.1` present | `qemu-system-x86 -version`, `-device help`, `-display help` |
| Debian archives | `deb.debian.org`, `security.debian.org`, `ftp.debian.org` all 200 in ≈12 ms | measured before `debootstrap` |

**Consequences accepted up front, not discovered later.**

1. Every virtual machine in this phase runs under **TCG**, software CPU emulation. A boot
   that succeeds here proves the image boots; it says nothing about speed on real hardware,
   and nothing in the validation report uses wall-clock time as a quality signal.
2. **No loop devices** means no partition table, filesystem or squashfs inside the image can
   be inspected by mounting it from the host. The image's structure is therefore read with
   `xorriso -find`, `isoinfo`-style directory listing and `unsquashfs -ls` — tools that do not
   need a block device — and the *behaviour* of the installed system is established only by
   booting it. `kpartx`, `losetup`, `fdisk` on a file and `apt install ./file.deb` against a
   mounted image are all unavailable, and the validation report says so rather than working
   around it silently.
3. `qemu-img`, `qcow2` and guest-side tooling still work: the guest kernel has loop and
   device-mapper, so the *installer* can partition and format its own virtual disk normally.
   The limitation is on the host's ability to look at a disk image from outside.

## 5. Package identity

The distribution cannot be called Mori OS while every package is called `cutefish-*`, and it
cannot rename them carelessly either: a package name is a distribution interface, so an
existing system has to be able to upgrade into the new name or it is stranded.

The plan and its evidence are in `PACKAGE_IDENTITY_MIGRATION.md`; what Phase 4 changed is in
`PHASE4-PACKAGING-INDEPENDENCE.md`. The shape of it: **binary package names move, source
package names do not**. A source name is what `apt` matches an upgrade on, so renaming one
strands every existing installation instead of migrating it.

## 6. Three things found the hard way

Recorded because they are architecture, not anecdote.

**`git 2.34.1` and `sparse-checkout`.** `git sparse-checkout set --cone <dirs>` on this
version treats `--cone` as the first pattern rather than as an option. The command exits 0,
the checkout completes, and `BUILD.gn` is simply not there — so Skia appeared to be fetched
and CMake then failed at `cmake/Skia.cmake:7`. `mori-toolkit` PR #3 fixes it by separating
`init --cone` from `set`, adds a completeness check for the files that must exist, and pins
the exact trees. Found because a build broke, not because a diff was read.

**`dpkg-divert` has one owner per path.** Asking for a divert of `/usr/lib/os-release` under a
second package name is not an additional record, it is an error:

```
dpkg-divert: error: 'diversion of ... by mori-release' clashes with
               'diversion of ... by cutefish-release'
```

`mori-release` ships `os-release` through a divert, so a renamed release package cannot be
installed on a system that already has the old one unless the preinst hands the divert over.
Verified against the real tool with `--instdir` and `--admindir` on a scratch root before the
maintainer script was written.

**An absolute symlink inside an image points at the host, not at the image.** `/etc/os-release`
inside a Mori root filesystem is a symlink to `/usr/lib/os-release`, and a validator that opens the
*resolved* path rather than reading the link *inside its own tree* reads the running system's file. Two
separate false confirmations came from this: `scripts/iso/read-from-iso.sh` printed Ubuntu's `os-release`
and exited 0 on a host that is not Mori, and the installed-system identity row in
`PHASE4-VM-VALIDATION.md` §9.4 was reported from the host's file before it was withdrawn and re-derived.
Both readers now resolve hops within the tree, refuse any `..`, any chain longer than six, and any target
that leaves the tree. The architectural rule this established: **nothing in the image is opened by absolute
path; every read is a read within a root, and a symlink that escapes that root is a finding about the image,
not a hint to follow.** See `PHASE4-QUALITY-REPORT.md` §2.5.

## 7. What is deliberately not in this phase

- **The icon theme rename.** `/usr/share/icons/Cutefish` is a path other software names,
  `Appearance/IconTheme` stores it as a value, and five repositories read it. It was to move after
  the first image booted; the image has now booted, was installed, and still ships that directory
  (`mori-os-validation-file-list.txt`), so the rename is deferred again for the real reason: it would
  change an artifact this phase has validated, and a rename that ships with no image rebuilt from it
  proves nothing about the rename.
- **D-Bus names, Wayland interface names, the `cutefish::` namespace, GSettings schemas.**
  These are software interfaces. Renaming one is a release with a compatibility window in
  both directions, which is a different piece of engineering from a rename that moves no
  files.
- **A published archive or a released ISO.** Mori operates no package archive and no download
  site, and configuring production publishing is not this phase's to authorise. The image
  produced here is a development and validation artifact: see `PHASE4-ISO-BUILD.md` for what
  it is, and `PHASE4-FINAL-REPORT.md` for what it is not.
