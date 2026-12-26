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

## 5. The image that was actually built

| fact | value |
| --- | --- |
| image | `mori-os-validation.iso`, **1,667,891,200 bytes** |
| SHA-256 | `ef6225890840a8b718f828245a37167b59e98fa7c75973afda8ba3740e0b584b` |
| build id of its packages | `20261226140957` |
| volume identifier | `MORI_LIVE_20261226-15:54` |
| build log | `/data/mori-p4/logs/iso-real-20261226T155440Z.log` |
| image validation | `scripts/vm/check-iso.sh` → **39 passed, 0 failed** (`/data/mori-p4/logs/iso-check-5.log`) |
| packages inside | **983** (`/data/mori-p4/vm/iso-check/package-manifest.tsv`, read out of the image's dpkg database, not out of the build log) |
| names still carrying the old brand | **18** `cutefish-*` binary packages — the transitional aliases this phase deliberately keeps, listed in `PHASE4-PACKAGING-INDEPENDENCE.md` |

It is a **development / validation image**, built against a loopback archive with
`[trusted=yes]`, unsigned, unpublished, with no download URL. It is not a release artifact and must
not be described as one.

It booted: `PHASE4-VM-VALIDATION.md` §5 records a UEFI/TCG live boot to `mori login:` and twelve
journeys measured inside it. That is the difference between this table and a claim.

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

## 7. Not established by this document

- Nothing in this file is evidence that an image boots. `PHASE4-VM-VALIDATION.md` carries the boot,
  journey and installation results, and states what has not been run.
- No installed system has been produced yet: the installer has never been driven against a real Mori
  guest from this host. `PHASE4-INSTALLER.md` records those attempts as they happen.
- The image is not published, has no URL, and must not be described as a release artifact.
