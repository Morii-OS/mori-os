# Phase 4 — ISO build

What the Mori OS image is built from, how it is assembled on this host, and what has actually
been measured rather than assumed. The image produced here is a **development and validation
image**: it is not published, there is no download URL for it, and its APT line names a
repository that exists only while the build is running. `PHASE4-ARCHITECTURE.md` explains why
the phase accepts an image in that state; this document records what was done to get one.

## 1. Toolchain, and what the host can and cannot do

| item | value |
| --- | --- |
| build root | `/data/mori-p4/chroot/trixie`, Debian 13 trixie, entered by `/root/bin/p4-chroot.sh` (`/root/p4` bound at `/work`) |
| image builder | live-build `1:20250505+deb13u1` |
| host tools added | `live-build xorriso syslinux syslinux-common isolinux grub-efi-amd64-bin grub-pc-bin grub-common squashfs-tools mtools debootstrap fakeroot dosfstools apt-utils` |
| `apt-ftparchive` | from `apt-utils`, which was **not** installed initially and is required by `debian/publish.sh` |
| loop devices | unusable — `losetup` fails, `modprobe loop` reports `Module loop not found` |
| `isohybrid`, `guestfish` | not present |
| KVM | absent (`/dev/kvm` missing); QEMU 6.2 runs TCG only |

The absence of loop devices is the reason every inspection in `scripts/vm/` reads the image as
a file — `xorriso -osirrox on -extract` for the ISO9660 tree, `unsquashfs` for the root
filesystem — instead of mounting it. It also means nothing here proves anything about how the
image behaves on real hardware; see `PHASE4-VM-VALIDATION.md`.

## 2. The rehearsal build, and what it settled

Before spending hours on a desktop build, a deliberately small image was built with the same
live-build version, the same host, the same configuration options that `iso/build.sh` passes.
Its purpose was to answer one question: **can this host produce a bootable hybrid image at
all, without loop devices?** It can.

| measured | value |
| --- | --- |
| command | `lb config … --binary-image iso-hybrid --initramfs live-boot` then `lb build` |
| result | `P: Build completed successfully`, `live-image-amd64.hybrid.iso` |
| size | 881,852,416 bytes |
| stages | bootstrap → packages → … → binary → `filesystem.squashfs` (0.7 GiB) → ISO |
| packages recorded in the image | 257 |
| boot record | `El Torito , MBR isohybrid cyl-align-on GPT APM` |
| volume id | `MORI_TEST_20261226-14:44` — from `--iso-volume "MORI_TEST_@ISOVOLUME_TS@"`, so live-build performed the timestamp substitution |

`scripts/vm/check-iso.sh` was then run against it for the first time on a real live-build
image: **25 passed, 12 failed, and all twelve failures are properties the rehearsal image
genuinely has** — it is a base system with no desktop, its `/usr/lib/os-release` is Debian's,
and its boot entries say `username=morilive hostname=mori-test` with no `splash`, because the
rehearsal deliberately used a different user. The passing half is what mattered: hybrid MBR,
El Torito catalogue, `/EFI/boot/bootx64.efi`, `/live/{filesystem.squashfs,vmlinuz,initrd.img}`,
and all four Primary Volume Descriptor identity fields read correctly.

Two false results were found by that run and fixed, and both are recorded in
`PHASE4-IMPLEMENTATION-LOG.md`: the boot-option checks were reading `isolinux.cfg`, which is a
four-line wrapper containing `include menu.cfg`, so no append line is ever in it; and the
options were matched as substrings, which `username=morilive` and `nosplash` and
`menu background splash.png` all satisfied. After the fix the same image fails precisely the
checks it should fail, and a fixture append line carrying `splash username=mori hostname=mori`
passes them. That is the negative-and-positive pair this phase requires before a check is
trusted.

## 3. What the medium says about itself

live-build passes its identity options to `xorriso -as mkisofs`, and the mapping is not obvious
from the names, so it was measured on images written with four distinct strings:

| live-build option | xorriso option | byte offset in the ISO | field's standard name |
| --- | --- | --- | --- |
| `--iso-volume` | `-V` | 32808 | Volume Identifier |
| `--iso-publisher` | `-publisher` | 33086 | (Abstract/Publisher area) |
| `--iso-preparer` | `-p` | 33214 | **Data Preparer** — not the Publisher |
| `--iso-application` | `-A` | 33342 | **Application Identifier** at the ECMA Publisher slot |

`xorriso` upper-cases these fields and strips spaces, so the image reports
`MORIOS;HTTPS://GITHUB.COM/MORII-OS` and `MORIOSLIVEIMAGE`. `check-iso.sh` compares what it
expects against what it reads, and the preparer field is deliberately left naming live-build:
that is the tool that built the image, and claiming otherwise in a validation artifact would be
a false statement about provenance.

## 4. How the real image is assembled

There is no published Mori archive — the owner has not authorised one, and `iso/build.sh`
refuses to invent one — so the build supplies the repository itself, locally, and says so:

1. `debian/build.sh` produces the packages into `out/debian` (see
   `PHASE4-PACKAGING-INDEPENDENCE.md` for the package set).
2. `debian/publish.sh trixie-nightly <dir>` lays them out as a suite and writes
   `dists/trixie-nightly/{Release,main/binary-amd64/Packages}`; debug symbols stay out. Verified
   against the pass-4 tree: `trixie-nightly (amd64): 10 packages` with valid indexes.
3. that directory is served on loopback, and `iso/build.sh` is run with

   ```sh
   MORI_APT_LINE="deb [trusted=yes] http://127.0.0.1:8099 trixie-nightly main" \
   MORI_SERIAL_CONSOLE="ttyS0,115200n8" \
     iso/build.sh mori-os-validation
   ```

   `[trusted=yes]` is honest about what this is: an unsigned local archive, not a release
   repository. `MORI_SERIAL_CONSOLE` adds `console=` to the boot entries for the validation
   boot only; it is not a release setting, which is why it is opt-in.
4. `scripts/vm/check-iso.sh` validates the file, and `scripts/iso/collect-artifacts.sh`
   gathers the artifacts: the SHA-256, the package manifest, the source provenance table, the
   dependency report, the file list, the build log, and the ISO validation report — all read
   out of the image rather than out of the build log, because the log records what the build
   asked for and the image records what it got.

## 5. The images that were actually built

Two images exist, both 1,667,891,200 bytes, and only the second is the artifact of record. The first
carried the `/etc/os-release` defect (section 6) and is kept so the defect remains reproducible; nothing
in Phase 4's conclusions is drawn from it except as that history.

| fact | image 1 (superseded) | image 2 (delivered) |
| --- | --- | --- |
| directory | `/root/p4/archives/iso-20261226140957/` | `/root/p4/archives/iso-20261226180943/` |
| SHA-256 | `ef6225890840a8b718f828245a37167b59e98fa7c75973afda8ba3740e0b584b` | `95b7d091c1bfc3bb56c393c302ccdaf6eafafe65b00636e72b65470c50320d8c` |
| overlay build id | `20261226140957` (single build) | base `20261226140957` + overlay `20261226180943` |
| volume identifier | `MORI_LIVE_20261226-15:54` | `MORI_LIVE_20261226-18:12` |
| build log | `/data/mori-p4/logs/iso-real-20261226T155440Z.log` | `/data/mori-p4/logs/iso-staged-20261226T181209Z.log` (558,454 B, also shipped as `artifacts/mori-os-validation-build.log`) |
| image validation | `iso-check-5.log` → 39 passed, 0 failed | `iso-check-6.log` → **39 passed, 0 failed**, shipped as `artifacts/mori-os-validation-iso-validation.txt` |
| `/etc/os-release` | `ID=debian` — the defect | `ID=mori`, `NAME="Mori OS"` — read out of the squashfs, not the build log |
| packages inside | 983 | **983** (`artifacts/package-manifest.tsv`, from the image's own dpkg database) |
| names still carrying the old brand | 18 | **18** `cutefish-*` binary packages — the transitional aliases this phase deliberately keeps, listed in `PHASE4-PACKAGING-INDEPENDENCE.md` |
| Mori-built packages | 25 | **25** flagged `built_by_mori`, from **25 distinct source packages** (27 provenance rows: `cutefish-desktop` is recorded once per build, 140957 / 174804 / 180943) |

The staged build's own words: `staged 25 source packages, 51 .deb files, from two builds`
(18:12:10), `build.sh exited 0` (18:26:16), `ISO OK: /root/p4/tmp/isobuild/iso/mori-os-validation.iso`
(18:26:26).

Both images are **development / validation images**, built against a loopback archive with
`[trusted=yes]`, unsigned, unpublished, with no download URL. Neither is a release artifact and neither
must be described as one.

Image 2 is the one that was booted, installed from, and journey-tested: `PHASE4-VM-VALIDATION.md` §5
records a UEFI/TCG live boot to `mori login:`, §9 records a full installation to a disposable disk, and
§10 records the fourteen Gate D journeys inside both the live session and the installed system. That is
the difference between this table and a claim.

`scripts/iso/read-from-iso.sh` is how the identity rows above were read: the delivered image's squashfs
is extracted and files are printed from it, so `ID=mori` and the two Wayland session files are statements
about bytes on the medium. Two controls were run with it, and both are recorded in
`PHASE4-DESKTOP-INTEGRATION.md`.

## 6. Two rebuilds this document has to be honest about

The first image carried a product defect — `/etc/os-release` answered Debian on a Mori system — and
fixing it turned into two more findings, both of which belong to the image build rather than to the
package build, because only the image build produced the conditions that exposed them.

**The archive was assembled from two builds, and says so.** A fix landing after a completed
hundred-minute build should not require rebuilding a hundred minutes of unchanged packages, and it
must not require a suite that quietly holds two versions of something. `scripts/iso/build-staged.sh`
stages one merged directory — whole source packages replaced, never single `.deb` files, because
`publish.sh` reads `.changes` and a `.changes` missing a binary is a broken release — publishes that,
and then refuses to continue unless the published index carries exactly one version of every package
and the `mori-release` it indexes is the overlay's. The result is a provenance manifest
(`/root/p4/tmp/iso-provenance.tsv`: package, version, architecture, build, source) in which the build
id is visible per package, because `debian/build.sh` put it in the version. The cost of spanning two
builds is disclosed in the artifact rather than hidden.

Two bugs in that staging logic were found by running it, each caught by a guard this script did not
have before:

- copying a release's files by globbing the `.changes` basename minus the extension — that basename
  ends in `_amd64`, so the glob matched nothing and `publish.sh` died on a missing `.dsc`. The file
  list now comes from the `.changes` itself, via `dcmd --no-changes --no-buildinfo`, which also has to
  be handed a path containing a slash: given a bare filename `dcmd` treats it as the command to exec.
- removing a replaced source package by filename prefix — `cutefish-desktop` also builds
  `mori-desktop`, `mori-release` and `cutefish-release`, so the base versions of those survived and
  the duplicate guard correctly aborted: `ABORT: two .deb files for the same binary package:
  cutefish-desktop cutefish-release mori-desktop mori-release`. The removal now follows the file list
  the `.changes` declares. The guard is what made the mistake visible; without it the image would have
  contained whichever copy `apt-ftparchive` happened to index first.

**The corrected package then failed the image build**, at `mori-release`'s preinst, because a
debootstrap/live-build tree already diverts `/etc/os-release` to `/etc/os-release.debootstrap` and
`dpkg-divert` refuses a second record for one path: `build.sh exited 123` at 18:01:47
(`/data/mori-p4/logs/iso-staged-20261226T175824Z.log`), with the same fault again in `postrm` while
cleaning up. The fix and the run that verified it in the ISO's own target system are in
`PHASE4-VM-VALIDATION.md` §6. A test that installs into a chroot without that foreign diversion could
never have found it.

## 7. What this document does and does not establish

Established, and where:

- The image boots, under UEFI/TCG, to a login prompt, and a Wayland session starts inside it —
  `PHASE4-VM-VALIDATION.md` §5 (live) and §9 (installed system, first boot from its own disk).
- The image installs. A full installation to a disposable qcow2 disk completed, the guest came back up
  on that disk — kernel `BOOT_IMAGE=/boot/vmlinuz-6.12.122+deb13-amd64` with
  `root=UUID=7d5fc60c-126c-4fe8-9ba0-4374d9a059e9`, root on `/dev/vda2` labelled `Mori`, and no
  `cutefish-installer` entry in its dpkg database — and the installer's own log was read back out of
  the installed filesystem. §9, and `PHASE4-INSTALLER.md`.
  **What that does not include:** `scripts/vm/boot-iso.sh:70` always passes `-cdrom`, so the ISO
  remained attached to the VM as an empty-but-present CD-ROM device during the disk boots. Nothing
  booted with the device removed from the command line, so "boots with no medium in the drive" is
  **not tested**, and it is listed as such in `PHASE4-QUALITY-REPORT.md` §7.
- The medium's contents match the identity claims made about them: **40 checks, 0 failed**
  (`iso-check-image2-artifact.log`), all read from the squashfs and the ISO9660 superblock rather than
  from a build log. The suite is shown to discriminate: the same script reports **39 passed, 1 failed**
  on the superseded image (`iso-check-image1-negative.log`), and the 39-check version that ran during
  image assembly (`iso-check-6.log`, shipped as `mori-os-validation-iso-validation-build.txt`) did not
  catch that defect, because every assertion read `/usr/lib/os-release`, which was already correct —
  see `PHASE4-QUALITY-REPORT.md` §2.5.

Not established here, and not to be inferred:

- **Nothing in this file is a security review.** The polkit rules, the vendored fetch scripts and the
  installer's D-Bus authorization surface are recorded as open findings in
  `PHASE4-QUALITY-REPORT.md` §5; Gate E is not declared passed.
- **Performance is unmeasured.** Everything below runs under QEMU TCG because this host has no
  `/dev/kvm`; a boot that takes the better part of an hour here is not a statement about real hardware,
  and no frame-rate, latency or memory figure in Phase 4 should be read as one.
- **No arm64 image.** The CI arm64 job failed on `dh_missing` (owner item) and no arm64 medium was built
  or booted; the amd64 job of the same run was cancelled from outside.
- The image is **not published**, has **no URL**, is **unsigned**, and must not be described as a release
  artifact. There is no download location to point anyone at.
- The transitional `cutefish-*` package names and the `org.cutefish.*` D-Bus and session identifiers are
  deliberately retained (see `PHASE4-PACKAGING-INDEPENDENCE.md`), so "the image still contains the string
  cutefish" is expected and is not evidence of an unfinished rename.

