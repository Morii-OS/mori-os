# Mori OS 1.2.0

Mori OS 1.2.0 is the first Mori release whose purpose is that nobody has to download anything to
get it. It is published into `trixie-nightly` — the suite an installed Mori 1.1 system already
trusts, from the URI its `mori-archive-keyring` gives it, under the key its keyring names — and an
existing installation reaches it with `mori-update` or the package manager, with no new image and no
change to its apt configuration.

Everything numbered below is either a change that is in the packages Mori publishes, or a measurement
taken on them or on the installed 1.1 system. Things that exist only on a branch are listed under
*What is not in 1.2.0*, because a release note that describes unmerged work is a claim about a system
nobody is running.

## What this release is

| | |
|---|---|
| Product | Mori OS 1.2.0 (`Mori OS 1.2.0 (trixie)`, `VERSION_ID="1.2.0"`) |
| Base | Debian 13 trixie, amd64 (x86_64) only |
| Archive | `https://raw.githubusercontent.com/Morii-OS/mori-os/archive/debian` |
| Suite / component / architectures | `trixie-nightly` / `main` / `amd64` |
| Signing key | primary `7B5704606FCE451848A2787197CAE3EB68F8D844`, signer `7C0B8F5FF26DC3C84C3CC6294C3F3EC1E23C384F`, valid until 2027-12-27T12:00:00Z |
| Packages | 34 binary packages in the index; 6 built for this release, 28 carried forward unchanged from the 1.1 publish |
| Release identity | stamped into `dists/trixie-nightly/Release` **before** it is signed, from `mori-packaging/debian/release-info` |
| Version reporting | `mori-release` writes `/usr/lib/os-release`; `/etc/os-release` is a symlink to it |
| Built from | `Morii-OS/mori-packaging` `mori/1.2.0`, packaging commits named under [Upstream tracking](UPSTREAM-TRACKING.md) |

## What is in it

### 1. The release identity is inside the signature

`debian/publish.sh` now stamps five fields into the index before signing it, and they are the only
place these strings live:

```
Mori-Version: 1.2.0
Mori-Release-Name: Mori OS 1.2.0 Validation
Mori-Channel: nightly
Mori-Release-Notes: https://github.com/Morii-OS/mori-os/releases/tag/morios-1.2.0
Mori-Release-Date: 2026-12-28
```

Measured on a signed rehearsal publish, not from the source: the fields above are what the
`Release` file of the laid-out suite carries, and `InRelease` was signed by
`7C0B8F5FF26DC3C84C3CC6294C3F3EC1E23C384F`.

Why that matters rather than being a detail: an installed system can report *the available release*
out of something it has already verified, instead of out of a string compiled into the desktop or
fetched from a web page the updater never authenticated. A release note URL is validated twice — once
when the index is written (`publish.sh` refuses a value that is not a Mori release page) and once when
it is read (`mori-update` drops a value that does not match `https://github.com/Morii-OS/mori-os/releases/…`,
and an index that reaches a desktop with a foreign URL has that refusal named instead of the link
shown). An archive cannot hand a desktop a link to click.

### 2. `mori-update` 7

A 1.1 system holds `mori-update` 4; 1.2.0 publishes 7. What came between, and what each of it was for:

- **5** — a package whose files are on the machine counts as installed. The installed set was read
  from dpkg records marked `ii` only, so an unpacked or half-configured package was invisible: the
  updater said the archive offered nothing while `apt` listed that same package upgradable. The read
  now takes the states that mean the files are there and still leaves out what is not on disk.
  Measured on the installed validation system, where a refused downgrade had left a desktop package
  half-configured.
- **6** — `apply` refreshes apt's lists when they disagree with the signed index. The archive gained
  a version while apt's cached lists held the older one, apt answered "already the newest version",
  and the updater reported only that the `.deb` "was not left in /var/cache/apt/archives by the
  download" — true, and useless, because it named neither cause nor remedy. `apply` now reads apt's
  candidate, runs one `apt-get update` when it is not the version the verified index offers, and if
  it still is not, refuses and names both versions.
- **7** — the release above: `status`, `check` and `verify` read `Mori-Version`, the release name,
  the channel, the date and the notes URL out of the verified index, and report a note URL that is
  not Mori's as refused rather than hiding it.
- **7** — pending rows carry their description, and the security reason when `debian/security-flags`
  names the version. `publish.sh` writes `XB-Mori-Security` into the index for those versions and
  aborts a publish whose flags name a version the index does not publish, so a security claim cannot
  rot into an assertion about a build nobody is shipping. `security-flags` carries no entry for this
  release by design: everything published before it was published before the file existed, so a
  system updating from 1.1 sees security counts only for what Mori has asserted since.
- **7** — a package the database says ought to be installed and is not is detected, reported, and is
  a reason to refuse an install. It is read from dpkg's own status triple rather than from the prose
  of `dpkg --audit`, which follows the locale and reports every package of a copied database as
  missing its admin files.
- **7** — an interrupted run is recorded as interrupted and says how to get out. Ctrl-C during the
  download leaves the installed system untouched, clears apt's partial fragments and records the
  stage; during the install the record carries what dpkg then reports as unconfigured. The guidance
  separates repairing the package set (`apt-get -f install`, or `mori-update rollback` to the retained
  files) from restoring a whole previous system, which this layout cannot do and which no message
  here claims. `rollback` refuses to "undo" a run that installed nothing.
- **7** — an unreadable package database is an error, not an empty system. `dpkg-query` writes its
  complaint to stderr and exits 2; the read merged stderr into stdout, saw text that was not a record,
  and returned nothing installed — which means no pending update, which means exit 0 and a desktop
  saying the system is up to date. A refusal to read now fails, and status reports `broken_unknown`
  rather than "nothing broken".
- **7** — an installed version ahead of the archive is reported instead of passing as "nothing to
  do", because Mori does not downgrade and a person cannot otherwise tell an empty archive, an
  unreachable one and an out-of-date one apart.

The commands are unchanged, so what a 1.1 operator types is what a 1.2.0 operator types: `status`,
`check`, `verify`, `apply`, `history`, `rollback`, `boot`, plus `run` (what the daily timer calls).
Nothing here claims a full-system rollback: the installer writes a single ext4 root with no
snapshotting, so the recovery surface is GRUB's list of installed kernels plus a package downgrade
from the retained `.deb` files, which is what `boot` and `rollback` report.

### 3. The version a running system reports is the release the archive names

`mori-desktop` and `mori-release` move to 1.2.0, and `mori-release` writes `VERSION_ID="1.2.0"` and
`PRETTY_NAME="Mori OS 1.2.0 (trixie)"` into `/usr/lib/os-release`. That is the number the updater
compares against and the number a desktop shows as the installed version, so after 1.2.0 it agrees
with what the signed index calls the release rather than with what the image was built from. The
number is written once, in the packaging changelog's upstream part, and `debian/rules` takes it from
there.

### 4. The metapackage no longer installs an apt source Mori does not operate

`debian/cutefish-desktop/debian/cutefish-reef.sources` and `cutefish-reef.asc` are deleted and their
`.install` lines with them, and `cutefish-desktop.maintscript` removes the conffile from systems that
already have it — dpkg otherwise keeps a conffile no package claims. Those files pointed a system at
`download.cutefish.org`: an archive Mori neither builds, signs nor revokes, naming amd64 and arm64.

Honest scope, because it would be easy to oversell: the **published 1.1 binaries ship no apt source
file at all** — `dpkg-deb -c` on `mori-desktop` and `cutefish-desktop` at `1.1+git20261226134006.5c70f75`
lists `/etc/firefox`, `/etc/modprobe.d` and the docs directory, nothing under `/etc/apt` — and the
1.1 image's `sources.list.d` holds `mori-os.sources` only. What 1.2.0 fixes for a 1.1 system is the
absence of a regression; what it fixes for a system installed from an image built before that was
caught is the removal of the third-party source and key.

## What is not in 1.2.0

- **The Mori Settings Software Update page.** It is written, and `Morii-OS/mori-settings`
  `mori/phase4-settings-release-page` passes its whole suite in CI — 190 tests, 0 failed, run
  `52357130139` — against `org.mori.Services` through a fake that answers the real interface. It is
  not in a published package: the `cutefish-settings` in `trixie-nightly` is still
  `1.0~git20261226125111.e67e0f0-1+ci20261226145134`, which talks to PackageKit, and Mori's CI builds
  each component from its default branch (`git ls-remote <repo> HEAD`), so a branch that has not been
  merged ships nothing. Upgrading to 1.2.0 today gets the updater and the release identity, not the
  page.
- **The seven Cutefish upstream ports.** Toolkit character fallback, file-manager selection under
  drag, terminal in-place prompt marks, compositor OSD glide, framework per-installation restart
  state and display snapping, settings display arrangement. Six of the seven are built and tested on
  their pull-request runs — 775, 33, 110, 183 and 200 tests, 0 failed — and none is merged. See
  [Upstream tracking](UPSTREAM-TRACKING.md) for the commits, the reasons the other thirteen were
  refused, and the merge order.
- **The Gate E security remediations.** S-1 (`org.cutefish.Installer` answering `allow_active=yes`,
  so any process in an active session could ask it to erase a disk), S-2 (six vendored fetch paths
  that execute or compile bytes nobody checked) and S-3 (a D-Bus reply error discarded instead of
  read) are written up with their fixes, and the fixes are open pull requests. No package in this
  archive contains them yet, so no `XB-Mori-Security` value claims they do.
- **A rebuilt WebKit.** The two upstream WebKit fixes reviewed for this release are refused for 1.2.0
  because taking them means shipping a WebKit build; they ride the next one.
- **ARM64.** Mori 1.2.0 is AMD64 only: the archive index declares `Architectures: amd64`, the
  updater refuses any other, the release gates fail a tree that carries another architecture, and
  upstream's arm64 packaging change was refused on purpose rather than deferred.
- **No performance work.** Nothing in this release is a benchmark or a claimed speedup. The numbers
  under *Measured* are sizes and runtimes of the checks themselves.

## What a 1.1 system sees (measured)

The 1.1 baseline used for these numbers is the installed validation system: 987 dpkg entries,
`mori-update` 4, `mori-release` `1.1+git20261226134006.5c70f75+ci20261226145134`,
`mori-archive-keyring` 1.

| measured | value |
|---|---|
| packages Mori offers it | 3 — `mori-desktop` 1.1 → 1.2.0, `mori-release` 1.1 → 1.2.0, `mori-update` 4 → 7 |
| published packages already at its installed version | 24 of 34 |
| published packages not installed on it | 7 — `cutefish-desktop`, `cutefish-release`, `cutefish-icon-theme`, `cutefish-qt-plugins`, `cutefish-wallpapers` (transitional rename targets, which apt does not install on its own), `cutefish-ghostty-vt-dev`, `cutefish-webkit` |
| installed-ahead-of-archive (downgrade) cases | 0 |
| version ordering | `dpkg --compare-versions 1.2.0 gt 1.1+git…+ci…` and `7 gt 4`, both true — dpkg's own ordering, because Mori's versions are git snapshots |
| archive configuration it needs | none. Same URI, suite, component, architecture and keyring; `mori-os.sources` is the only entry in `/etc/apt/sources.list.d` on the installed system, and it is what the new index is read through |

The same path was already measured end to end on that machine before this release: the installed
system detected, verified and installed `mori-update` 4 → 6 from the published archive at
2026-12-28T12:42:55Z, recording the signing subkey in the history line and byte-checking the download
against the published SHA-256. 1.2.0 is that same operation with more packages in it, and it is
re-measured against the published archive as part of this release's validation.

## Upgrading from 1.1

On the installed system, as root — the updater is the privileged path and Settings never runs a
package manager as the user:

```shell
mori-update check          # refresh, authenticate the index, report what is pending
mori-update verify         # the trust chain: key, fingerprint, expiry, index hash
mori-update status         # what is pending and why, in words
mori-update apply --yes    # download and install the pending set
mori-update history        # the run just recorded, with the key that signed it
```

Whether a reboot is needed is the updater's answer, not an operator's guess: `RestartNeeded` is
derived from the signed index and the installed kernel rather than from a package manager's
general-purpose restart flag, and the updater never removes the package holding the running kernel.
For this pending set no reboot is expected, because none of the three packages ships a loaded library,
a running daemon binary or a kernel module — and the VM test for this release records what the updater
actually reports rather than what is assumed here. A release that does carry a library or a kernel is
when a restart becomes required, and the updater is the thing that says so.

Nothing about the archive changes for the machine: same URI, same suite, same keyring, same conffile.
If an update is interrupted, `mori-update status` names the stage and the repair, and
`mori-update rollback <identifier>` puts a recorded set back — a package-set rollback, not a system
restore.

## Measured

- `debian/ci/release-gates.sh` on the packaging branch, in CI run `52354552312`: **12 gates passed,
  0 failed, 3 not run, of 15** — release-identity 39 checks, security-config 51, updater 94, dbus 223,
  publish 63, publish-archive 43, iso-archive 86, live-archive 19, plus the secrets, identity,
  rename-metadata and updater-files gates. The three not run need a signing host, a container or an
  install, and are named rather than assumed; `key-custody` is not run in CI because a CI-run key is a
  throwaway key and the gate is about the real one.
- Publish rehearsal of exactly this release, laid out and signed with the archive key and then refused
  or accepted by `debian/publish-archive.sh --dry-run`: "signed and verified by key 4C3F3EC1E23C384F
  (valid until 2027-12-27)", "34 packages across 1 index, all present and hashing to what the signed
  index records", "would force-publish one commit of 167 files".
- Binary index of the published suite: 42,842 bytes, 34 packages, `Architectures: amd64`.
- Test suites: `mori-settings` 190/190 in CI; the port branches as counted above.
- Network throughput seen by the installed VM during an update, for scale and not as a claim: 62.7 kB
  in 4 s over QEMU/TCG.

## Known limitations

- The Settings Software Update page is not in any published package yet, for the reason recorded
  above. Until `mori-settings` merges and the archive is rebuilt from `main`, `cutefish-settings` in
  `trixie-nightly` is the PackageKit-era build and the update path is the command line.
- Testing is virtual. The 1.1 baseline system was installed and updated under QEMU/TCG with no KVM, no
  GPU paths and no real hardware; nothing here is a physical-hardware validation.
- The archive has no domain of its own and is served from a branch of the release repository over
  `raw.githubusercontent.com`. `mori-archive-keyring` ships that URI as a conffile, so moving the
  archive is a package update rather than a reinstall.
- The published suite carries no source index: `main/source/Sources.xz` is an empty stream, so
  `deb-src` is not usable against it.
- Reproducibility is measured at package and archive level — every published file hashed against the
  signed index — not for a whole image.
- The Mori 1.1 image remains what it is. 1.2.0 does not replace it and no ISO is part of this release;
  the image a person installs today still has to make one ordinary update to arrive at 1.2.0.

## Checksums of what was built for 1.2.0

```
826b2e935d498d87d61d21bf3de1579f86bb51f3daef10fcdd16c197a43807c0  cutefish-desktop_1.2.0_all.deb
72af0f05eacf80bd4fe14aabe3ce5ebbce90fa6069cc93c4c3fbdd704dd74195  cutefish-release_1.2.0_all.deb
66c344e011d1e81a9281e92ccfc559c9c504f7a92a70abd45d55dec52c8e3f39  mori-desktop_1.2.0_all.deb
fdbee32ed53bd9a5215aa92eaf5dd229a6bf3d1a3a7fca5adac68bd950ffa15c  mori-release_1.2.0_all.deb
9cb344da803139c084bc0527f5de25dfab8199b4d81097cd553218957defecd6  mori-update_7_all.deb
6e83f6224bdca6201c280326d19341da463b083fce489638a5310b20a70320d5  mori-archive-keyring_1_all.deb
```
