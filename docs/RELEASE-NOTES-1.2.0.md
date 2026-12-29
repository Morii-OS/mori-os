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
| Packages | 34 binary packages in the index; 6 rebuilt for this release - `cutefish-desktop`, `cutefish-release`, `mori-desktop`, `mori-release` at 1.2.0 and `mori-update` 7 from the packaging branch, plus `cutefish-settings` from `mori-settings` `ab06c06` as built by CI run `52437226767` - and 28 carried forward byte-for-byte from the 1.1 publish |
| Release identity | stamped into `dists/trixie-nightly/Release` **before** it is signed, from `mori-packaging/debian/release-info` |
| Version reporting | `mori-release` writes `/usr/lib/os-release`; `/etc/os-release` is a symlink to it |
| Built from | `Morii-OS/mori-packaging` `mori/1.2.0`, packaging commits named under [Upstream tracking](UPSTREAM-TRACKING.md), and `Morii-OS/mori-settings` `ab06c06` on its default branch |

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

### 5. Settings > Software Update, in the package a system installs

The page is on `Morii-OS/mori-settings` `main`, merged as `ab06c061b972bce4108ec1c6c1d5a03d67b5946f`
(pull request #8, from branch `mori/phase4-settings-release-page` at `bfc655a`, merged with the owner's
approval of that one branch and of nothing else). Mori CI builds each component from its default branch,
so it is now a package: `cutefish-settings` `1.0~git20261229025721.ab06c06-1+ci20261229030012`,
SHA-256 `e691157f6152c7279f9faa08122a0dcb16dad9e9aa74aea3e03ff38e24229294`, from run `52437226767`,
replaces the PackageKit-era `1.0~git20261226125111.e67e0f0-1+ci20261226145134` in the same index entry.
An installed 1.1 system is offered it by `mori-update apply` the way it is offered anything else.
The merged build is also the tested one: `mori-settings` run `52437103248` on `main` at `ab06c06`
reports **100% tests passed, 0 failed out of 190** (one skipped, `SoundPageTest.MultipleDevices`, which
needs audio hardware), among them 17 `SoftwareUpdatePageTest` cases covering the release lines, the
security count, the notes allowlist, the refusal path and the recovery text.

What is measured from the shipped artifact, rather than from a source tree:

- `debian/ci/settings-update-page-check.sh` (packaging `6ee71eb`) is a release gate that looks only at a
  `.deb`. On the package this release publishes: **23 checks passed, 0 failed**. On the `cutefish-settings`
  in the published 1.1 archive: **4 passed, 19 failed**. The difference between those two runs is the page.
- `evidence/1.2.0-package-contract-check.py` reads the interface out of the shipped updater — the exported
  bus name, path, interface, **28 properties and 6 methods** come from `usr/lib/mori-update/mori-update-service`
  inside the package — and then asks whether the shipped Settings binary materialises each one:
  **gaps: 0** for this pair, **gaps: 54** for the published 1.1 settings package. That harness exists
  because a `strings` grep is not a check: a short C++ literal handed to a `std::string` parameter is
  assembled on the stack (`movl $0x72666552,0x10(%rsp)` then `movl $0x68736572,0x13(%rsp)` for
  `Refresh`), so the name never appears as bytes next to each other, and the first version of this check
  reported ten names missing that the binary does ask for.
- The state the page shows is the updater's, not its own: `org.mori.Services` at
  `/org/mori/Services/SoftwareUpdate`, interface `org.mori.Services.SoftwareUpdate`, over the system bus,
  with the privileged work behind a polkit action. Settings holds no privilege and runs no package manager
  as the user; `State`, `Pending`, `Phase`, `Progress`, `History`, `Recovery`, `Release` and the rest are
  what the service publishes, and the notes link only appears if the verified index named it.
- The pending set a 1.1 system is therefore offered is **4 packages, 1.2 MiB** — measured under
  [What a 1.1 system sees](#what-a-11-system-sees-measured) against a rehearsal archive laid out and
  signed exactly as this release is published.

## What is not in 1.2.0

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
| packages Mori offers it | 4 — `cutefish-settings` `1.0~git20261226125111.e67e0f0-1+ci20261226145134` → `1.0~git20261229025721.ab06c06-1+ci20261229030012`, `mori-desktop` 1.1 → 1.2.0, `mori-release` 1.1 → 1.2.0, `mori-update` 4 → 7 |
| size of that set | 1,226,412 bytes (1.2 MiB) as the signed index records them |
| published packages already at its installed version | 23 of 34, byte-for-byte the same files the 1.1 archive serves |
| published packages not installed on it | 7 — `cutefish-desktop`, `cutefish-release`, `cutefish-icon-theme`, `cutefish-qt-plugins`, `cutefish-wallpapers` (transitional rename targets, which apt does not install on its own), `cutefish-ghostty-vt-dev`, `cutefish-webkit` |
| installed-ahead-of-archive (downgrade) cases | 0 |
| version ordering | `dpkg --compare-versions 1.2.0 gt 1.1+git…+ci…` and `7 gt 4`, both true — dpkg's own ordering, because Mori's versions are git snapshots |
| archive configuration it needs | none. Same URI, suite, component, architecture and keyring; `mori-os.sources` is the only entry in `/etc/apt/sources.list.d` on the installed system, and it is what the new index is read through |

Counted by package name with a deb822 stanza parser over the published index and the installed manifest,
not by aligning two listings by row order — an earlier pass that did that produced a false diff, naming
`cutefish-disk-utility` and `xdg-desktop-portal-cutefish` as changed when only the pairing moved. The
arithmetic closes: 4 + 23 + 7 = 34.

One baseline note, because the validation machine is not pristine: it already took the `mori-update`
4 → 6 update during the 1.1 work, so the run against the published archive offers it 6 → 7 and reports
3 packages while a first-boot system from the same image sees 4. Both are the same pending set.

The same path was already measured end to end on that machine before this release: the installed
system detected, verified and installed `mori-update` 4 → 6 from the published archive at
2026-12-28T12:42:55Z, recording the signing subkey in the history line and byte-checking the download
against the published SHA-256. 1.2.0 is that same operation with more packages in it, and it has been
re-measured that way against the archive as published: see
[The upgrade, measured on the published archive](#the-upgrade-measured-on-the-published-archive).

## The upgrade, measured on the published archive

1.2.0 was published on 2026-12-29 as commit `9005a256ee14732d5a509d7ecd376b8d4dada484` on the `archive`
branch of `Morii-OS/mori-os`, replacing `cf19f41b7b1e5b612b5105eb768b2e0447cf00e2`, which is the recovery
point if this publish ever has to be put back. `debian/publish-archive.sh` refused to push until the tree
verified against the keyring an installed system ships: *"signed and verified by key
4C3F3EC1E23C384F (valid until 2027-12-27T12:00:00Z)"*, *"34 packages across 1 index(es), all present and
hashing to what the signed index records"*.

Checked again from outside afterwards, with no token, no signing key and no local copy of the tree - only
the URI `mori-archive-keyring` ships - by `evidence/verify-published-120.py`, transcript
`evidence/1.2.0-published-archive-verification.txt`:

| measured on the published archive | value |
|---|---|
| `InRelease` | 3,311 bytes, SHA-256 `a623587717cdd9c73ffe43161c0d350110aa636def0a1342c5027fd334cd4af5`, `gpgv` exit 0 against the keyring the shipped keyring package installs, signed EDDSA `7C0B8F5FF26DC3C84C3CC6294C3F3EC1E23C384F` |
| detached signature | `Release` 3,034 bytes and `Release.gpg` 228 bytes, also verifying with `gpgv` exit 0 |
| release identity inside the signature | `Mori-Version: 1.2.0`, `Mori-Release-Name: Mori OS 1.2.0 Validation`, `Mori-Channel: nightly`, `Mori-Release-Notes: .../releases/tag/morios-1.2.0`, `Mori-Release-Date: 2026-12-28`, `Architectures: amd64`, `Components: main` |
| files the signature names | 6 index files fetched, 0 size or hash mismatches |
| pool | 34 `.deb` files fetched anonymously, 63 MB, 0 mismatches against the hashes the index records |
| sources | `main/source/Sources{,.gz,.xz}` verify; 5,012 bytes uncompressed, 3 stanzas - `cutefish-desktop`, `cutefish-settings`, `mori-update` |
| security labels | 0 packages carry `XB-Mori-Security`, because no Gate E fix is in this archive - see *What is not in 1.2.0* |

Then an installed 1.1 system took the release through it, on a fresh qcow2 overlay of the 1.1 validation
disk so the base image was never written, under QEMU/TCG, booting from its own disk with no medium in the
drive. Nothing was configured for the test: `/etc/apt/sources.list.d/mori-os.sources` (SHA-256
`65b908e34db1ced55b416d3ea12e16a359f7f3c7990b4807bbbdf2f9ec6b5e94`) was the only file in
`sources.list.d` before the run and byte-identical after it. Transcript
`evidence/1.2.0-vm-live-upgrade-clean.txt`, manifest `evidence/1.2.0-vm-live-manifest-clean.txt`.

| the journey, as the machine reported it | measured |
|---|---|
| starting state | `Mori OS 1.1 (trixie)`, kernel 6.12.122+deb13-amd64, 27 Mori and Cutefish packages, `mori-update` 6, `dpkg --audit` empty, updater lock free |
| `apt-get update` alone | candidate `mori-desktop` 1.2.0, candidate `cutefish-settings` `1.0~git20261229025721.ab06c06-1+ci20261229030012`, both from the shipped URI |
| `mori-update status` | `available`, **4 packages, 1.2 MiB** (1,226,412 bytes), naming each transition |
| `mori-update verify` | keyring, signer `7C0B8F5F…`, ship key `97CAE3EB68F8D844`, `main/binary-amd64/Packages` SHA-256 `68D2BCF2…` *verified against the signed Release*, 34 offered / 23 amd64 |
| `mori-update apply --yes` | started 2026-12-29T05:42:24Z, finished 05:50:12Z, exit 0: *"Installed. History record 20261229T054256Z-1a97."* |
| immediately after | `dpkg --audit` empty; `mori-update history` shows the record as `ok`, 4 package(s), naming the signing subkey; a retained set for it exists; the lock is free; a second `apply` says *Nothing to do* |
| identity now reported | `/etc/os-release` and `/usr/lib/os-release` both `Mori OS 1.2.0 (trixie)`, `VERSION_ID="1.2.0"`; `cutefish-settings` ab06c06, `mori-desktop` 1.2.0, `mori-release` 1.2.0, `mori-update` 7 |
| the binary that arrived | `/usr/bin/cutefish-settings` SHA-256 `e86313b06c89f71c637c6b4248105d477c0fa0d4240e08887b99e5b66ede89cb`, byte-identical to the file extracted from the `.deb` apt downloaded and hashed against the signed index |
| what the installed page asks for | names `org.mori.Services`, `/org/mori/Services/SoftwareUpdate`, `org.mori.Services.SoftwareUpdate`, the release, recovery, history, list and `SetAutomatic` model paths; no `org.freedesktop.PackageKit` bus name left in the binary; ships its own sidebar icon |
| what the installed service answers | **28 of 28** properties, after a completed check: `State` `up-to-date`, `Version` `1.2.0`, `UpdaterVersion` `7`, `IndexSha256` `68D2BCF2…`, `Release` `a{ss}` with 10 entries including the name and the notes URL, `History` `a(ssss)` with 3 rows, `PendingDetails` empty because nothing is pending, `SecurityCount` 0, `Behind` 0, `Broken` 0, `Recovery` naming the running kernel and the four GRUB entries |
| privilege | `SetAutomatic b false` accepted and restored to `b true`; the same `Update` call from uid 1000 refused - `org.mori.services.softwareupdate.install` needs root, and no polkit authority is present for a non-root caller on that bus |

Two other boots of the same published archive are part of this evidence rather than tidied away.

An interruption run (`evidence/1.2.0-vm-live-upgrade.txt`) sent `SIGTERM` to an apply 180 s in, while the
system still ran `mori-update` 6: the updater exited 143 and **wrote no history record**, while the apt
process it had spawned went on to finish the installation, and for a few minutes `dpkg` reported three
packages half-configured (`dbus`, `desktop-file-utils`, `initramfs-tools`). The updater saw that and said
so - `status` listed them under `broken:` and named `apt-get -f install` as the repair, which is the
recovery information Phase 3 was for - and a later read showed a clean audit. The same boot refused a
tampered `InRelease` (`blocked`, exit 2: *"is not signed by the key in
/usr/share/keyrings/mori-os-archive-keyring.gpg"*, with `gpgv`'s CRC error quoted beneath it) and refused
an archive made unreachable by name (both `check` and `apply` exit 2, nothing installed, `/etc/hosts`
restored byte-identical).

That boot's first attempt at a forged-index test was **vacuous**, and saying so is the point: it appended a
`mori-forged` stanza to `main/binary-amd64/Packages`, and `mori-update` reads `Packages.xz` when the signed
Release names one (`usr/sbin/mori-update`, `candidates = [Packages.xz, Packages.gz, Packages]`), so nothing
was tampered with in the file that is hashed. Re-run against the file the updater actually reads
(`evidence/1.2.0-vm-repair-and-forged-index.txt`): a pristine copy of the published index verified with exit
0, the same tree carrying one forged package came back `blocked` with exit 2 and both hashes named -
*`main/binary-amd64/Packages.xz` hashes to `7C6799AD…`, the signed index says `68D2BCF2…`* - and restoring
the original `.xz` made it verify again.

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

Whether a reboot is needed is the updater's answer, not an operator's guess, and the answer is
derived from Mori's own record rather than from apt's or `needrestart`'s restart flag: `RestartNeeded`
is true when a history record of a completed apply carries the boot id of a boot other than the one now
running - in plain words, "an update was installed that this boot has not been through". The updater also
never lets the transaction remove the package holding the running kernel, which is what would make a
reboot impossible rather than merely advisable.

What that means on the machine this release was tested on, measured rather than assumed: that disk had
already taken two `mori-update` applies in earlier boots during the 1.1 work, so after the upgrade to
1.2.0 the service reported `RestartNeeded` **true** while `State` read as `up-to-date`, because `State`
comes from the status file the check just wrote and `RestartNeeded` from the history, and the two are
reconciled on the next history read rather than merged into one verdict. The page shows both answers.
Nothing in this release ships a kernel, a kernel module or a shared library, so the reboot these records
ask for is not owed to 1.2.0 itself; and one of the four packages is a desktop application,
`cutefish-settings`, so a Settings window already open keeps the old binary until it is closed and
reopened, which is an application restart and not the same claim.

Nothing about the archive changes for the machine: same URI, same suite, same keyring, same conffile.
If an update is interrupted, `mori-update status` names the stage and the repair, and
`mori-update rollback <identifier>` puts a recorded set back — a package-set rollback, not a system
restore.

After `apply`, Settings › Software Update is the same state read over D-Bus rather than re-typed: the page
names the archive it trusted, the fingerprint that signed it, the release the index called available, the
pending set with its sizes, the history and what a rollback would bring back. It computes none of that, and
installing from it is the service's privileged `Update`, refused for a caller polkit does not authorise.

## Measured

- `debian/ci/release-gates.sh` run over the tree that produced this release, with the CI-built settings
  package staged as build output and the `settings-page` gate in the suite (packaging `6ee71eb`):
  **14 gates passed, 0 failed, 2 not run, of 16** — release-identity 39 checks, security-config 51,
  updater 94, dbus 223, settings-page 23, publish 63, publish-archive 43, iso-archive 86, live-archive 19,
  key-custody 41, each 0 failed, plus the secrets, identity, rename-metadata and updater-files gates. The
  two not run need something this host does not have: `migration` a Debian 13 container, `install` the
  install job in `.github/workflows/build.yml`. They are named rather than assumed.
- The same suite in CI, run `52437226767` dispatched on the packaging branch at head `343e223`: the
  Release gates job **12 passed, 0 failed, 3 not run, of 15** (that commit did not yet carry the
  `settings-page` gate, and `key-custody` is not run in CI because a CI-run key is a throwaway key),
  `Debian 13 amd64` and `WebKit amd64` built, and the artifact `packages-amd64` (id `18112512087`) holds
  the `cutefish-settings` this release publishes. Its `Repository` job failed on purpose and said why:
  *"no APT_SIGNING_KEY, and an unsigned archive is not something a Mori system can install from, so it is
  not published."* That repository has **0** Actions secrets, so CI cannot sign; no check was weakened to
  make it pass, and the archive was signed instead on a host holding the real key.
- Publish rehearsal of exactly this release — the six rebuilt packages and the 28 carried files, laid out
  and signed with the archive key — then `debian/publish-archive.sh --dry-run` against the real URI:
  "signed and verified by key 4C3F3EC1E23C384F (valid until 2027-12-27T12:00:00Z)", "34 packages across
  1 index(es), all present and hashing to what the signed index records", "would force-publish one commit
  of 169 files". Every pool file was hashed again after layout: 28 are byte-identical to what the 1.1
  archive serves today, 6 are new.
- Index size: this publish writes a 42,282-byte binary index for 34 packages with `Architectures: amd64`;
  the 1.1 index published now is 42,842 bytes for the same 34 names.
- The updater the released package installs, run as an installed system runs it: `mori-update` 7 extracted
  from the published pool `.deb`, against that signed rehearsal tree, with a fixture dpkg database holding
  the 1.1 installed set. `verify` names the keyring, the signing subkey `7C0B8F5FF26DC3C84C3CC6294C3F3EC1E23C384F`,
  the ship key `97CAE3EB68F8D844`, the index SHA-256 verified inside the signed `Release`, 34 packages
  offered and 23 for amd64, release 1.2.0, name, channel and notes URL; `status` reports *available*,
  **4 pending, 1.2 MiB**; `history` says no update has been applied; `boot` names the running kernel and
  reports that GRUB config is not found on this host. A sources file whose `Signed-By` is not the
  configured keyring ends as `blocked` with the mismatch named and nothing offered.
  Transcript: `evidence/1.2.0-shipped-updater-rehearsal-2.txt`.
- Test suites: `mori-settings` 190 tests, 0 failed, on `main` at `ab06c06` (run `52437103248`); the port
  branches as counted above.
- Network throughput seen by the installed VM during an update, for scale and not as a claim: 62.7 kB
  in 4 s over QEMU/TCG.

## Known limitations

- A check on a `.deb` stops at the package. The Settings page is in the published package and is measured
  against its bytes — the 23-check gate, the 0-gap contract harness, the 17 page tests — and against what
  an installed system's `cutefish-settings` binary and running `org.mori.Services` service report after
  the upgrade. These notes claim no desktop-session walkthrough and no screenshot of the page rendered in
  a running Mori session; that is not what was observed here.
- `mori-update apply` cannot complete against a `file://` archive. A fixture tree served as
  `file:///var/tmp/repo120` made apt report a successful local fetch - `Get:1 file:/var/tmp/repo120
  trixie-nightly/main amd64 cutefish-settings amd64 ... [1,182 kB]`, exit 0 - and leave
  `/var/cache/apt/archives` holding the one `.deb` that was already there, which is the directory the
  updater hashes before it installs, so apply stopped with the index-and-apt mismatch and "Nothing was
  installed". The same tree served over `http://127.0.0.1:8000` fetched 1,182 kB, wrote the file into the
  cache and applied cleanly. So the cause is apt's local-file method, not Mori's updater, and the Mori
  archive is `https://` - but the message names the file it could not hash and not the scheme that hid it,
  which is a poor diagnosis for anyone pointing `URI` at a directory.
- A 1.1 system cannot show what 1.2.0 offers until it takes 1.2.0. The updater the 1.1 image ships is
  version 6, and on it `mori-update check --json` returns the release identity fields as null - `version`,
  `name`, `channel`, `index date`, `notes`, `security`, `broken`, `broken_unknown` all `None`, while the
  fields v6 does have (`pending=4`, `bytes=1226412`, `index-sha256=68D2BCF205F191F7…`, suite, architecture,
  fingerprint, signer) are correct. Over D-Bus the same v6 service has no `Release`, `PendingDetails`,
  `SecurityCount`, `Behind`, `Broken` or `BrokenUnknown` property at all - six of the 28 - which is why the
  Settings page in 1.2.0 is paired with `mori-update` 7 in the same apply and is measured on the upgraded
  system, not the pre-upgrade one.
- An apply killed with SIGTERM leaves no history record. On a 1.1 system - updater v6 - `apply --yes` was
  sent SIGTERM about 180 s into a run whose `apt` child was still working. It exited 143, recorded nothing
  in `mori-update history`, left `/run/lock/mori-update.lock` held, and left `dpkg --audit` reporting three
  packages (`dbus`, `desktop-file-utils`, `initramfs-tools`) only half-configured; that `apt` child went on
  to finish the installation by itself, which is why the next `apply` on that boot said *Nothing to do*.
  v7 writes an interruption record through `carry_apply_interrupt`, but the handler that reaches it covers
  `KeyboardInterrupt` - `usr/sbin/mori-update` installs no SIGTERM handler - and the SIGTERM case was not
  re-measured against v7. What is covered there is the record's content, in unit tests
  (`debian/ci/test-mori-update.sh`, step 18), and the recovery answer the kill produced was right: `status`
  named the three broken packages and `apt-get -f install` as the repair.
- The archive is signed on an engineering host holding the custody key, not by CI. GitHub Actions cannot
  sign it — `Morii-OS/mori-packaging` has no secrets, and its Repository job says so and refuses to publish
  rather than pushing an unsigned tree. Moving the key into `APT_SIGNING_KEY` would be an owner's decision
  about a private signing key, not something to do to make a job green.
- Builds are not bit-for-bit reproducible, so a carried package is carried as a file rather than rebuilt.
  `mori-archive-keyring` 1 is one case worth naming: the local rebuild's container hashes
  `6e83f6224bdca6201c280326d19341da463b083fce489638a5310b20a70320d5` where the published file is
  `27ae25a5c5457127287fb469d5d18ef0d78c574e08561c66c4b0c33773e70327`, and `diff -r` of the extracted trees
  and `dpkg-deb -f` of the control fields find no difference — the change is in container bytes alone.
  Republishing the same version with different bytes would invalidate what every installed system already
  has cached, so the published file is the one this archive serves.
- Testing is virtual. The 1.1 baseline system was installed and updated under QEMU/TCG with no KVM, no
  GPU paths and no real hardware; nothing here is a physical-hardware validation.
- The archive has no domain of its own and is served from a branch of the release repository over
  `raw.githubusercontent.com`. `mori-archive-keyring` ships that URI as a conffile, so moving the
  archive is a package update rather than a reinstall.
- The source index covers only what Mori built for itself. This publish writes three source stanzas
  (`cutefish-desktop`, `cutefish-settings`, `mori-update`) with their `.dsc` and tarballs; the 25 source
  packages carried forward have no source entries, because the 1.1 suite had none — its
  `main/source/Sources.xz` is a 32-byte empty stream. `deb-src` against Mori's archive is still not a
  complete way to obtain sources, and no shipped `mori-os.sources` enables it.
- Reproducibility is measured at package and archive level — every published file hashed against the
  signed index — not for a whole image.
- The Mori 1.1 image remains what it is. 1.2.0 does not replace it and no ISO is part of this release;
  the image a person installs today still has to make one ordinary update to arrive at 1.2.0.

## Checksums of what was built for 1.2.0

The six binary packages whose bytes change in this publish. The other 28 files in the pool are the ones
the 1.1 archive already serves, byte for byte, and every file in the index is hashed again on the client
against the signed `Release`.

```
1871bf7ae40a98a04c38cd91a8a049ba92e3b81bce5970ac70d64e81a4e6161f  cutefish-desktop_1.2.0_all.deb
25b8b7a535bc2102d74b047f86ef71d6e78e9221dd6c58f762cf7aaef8d335d4  cutefish-release_1.2.0_all.deb
e691157f6152c7279f9faa08122a0dcb16dad9e9aa74aea3e03ff38e24229294  cutefish-settings_1.0~git20261229025721.ab06c06-1+ci20261229030012_amd64.deb
ca761faaa6027b62cbce2f5a51fc42b57d81503f9174548d369e8a2c9a9a7bcd  mori-desktop_1.2.0_all.deb
b8263b7630077d5b83949f67d603f237df548b504e5044de3e1801a744db99de  mori-release_1.2.0_all.deb
9cb344da803139c084bc0527f5de25dfab8199b4d81097cd553218957defecd6  mori-update_7_all.deb
```
