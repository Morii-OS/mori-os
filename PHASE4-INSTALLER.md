# Phase 4 — Installer

Scope of this document: what Mori's installer actually is, what Phase 4 changed in it, how it was driven
and validated without a screen, and what the exercise proved about it. The VM evidence lives in
`PHASE4-VM-VALIDATION.md` §9; the numbers quoted here are from those runs, not alongside them.

Nothing here renames a package. The installer is still `cutefish-installer` in the archive, still
`/usr/bin/cutefish-installer`, still `org.cutefish.Installer` on D-Bus. Those are software interfaces other
components and scripts call by spelling, and moving them is a release with a compatibility window, not a
branding change — see `PHASE4-PACKAGING-INDEPENDENCE.md`. What Phase 4 did was **install with it, for real,
and record what happened**.

## 1. What the installer is

Two programs, one of which is the product:

| part | what it is |
| --- | --- |
| `cutefish-installer` (daemon) | a D-Bus-activated service, `org.cutefish.Installer` at `/org/cutefish/Installer`; the unit is `static` and `inactive` until something calls it — measured on the live image as `installer unit: static, inactive` |
| the GUI | a Qt front end to that service. It has no privileged logic of its own |

The interface, from `daemon/installerservice.cpp` and `common/installer.cpp`:

- methods `GetDisks`, `Install`; property `Running`; signals `Progress`, `Finished`.
- `Install` takes one `a{sv}` dictionary. Six keys are required — `disk`, `fullName`, `userName`,
  `password`, `hostName`, `timeZone` — and `language`, `picture`, `encryptionPassword`, `keyboardLayout` and
  `partitioning` are optional (`common/installer.cpp:45-85`; an absent required key or a non-string value
  makes `optionsFromMap` return `nullopt`).
- An empty `partitioning` means "erase the whole disk" — `const bool erase = options.partitioning.empty();`
  in `checkOptions()`. That is the mode every run in this phase used, on a disposable qcow2.
- The service refuses to run unless it is on a live medium, and it will not touch a disk under 16 GB
  (`installer::kMinimumDiskSize`).
- `checkOptions()` runs **before** the polkit authorisation and before anything is written
  (`daemon/installerservice.cpp:130-141`). That ordering is what made headless validation safe: a probe can
  ask the real service a question it is known to refuse, and learn the argument encoding from the wording of
  the refusal, without starting an installation.

## 2. What Phase 4 changed

`mori-installer` `main` is at `3acccf3`, which is what the validated image carries
(`cutefish-installer 1.0~git20261226133045.3acccf3-1+ci20261226140957`, provenance row in
`/root/p4/archives/iso-20261226180943/artifacts/source-provenance.tsv`). Two commits landed in this phase:

- `4fc415d` (PR #7) — the upstream attribution link, which had been pointing at a repository that is not
  the upstream project. Merged; PR #6, which would have reverted it, was closed as superseded
  (`PR-TRIAGE.md`).
- `3acccf3` (PR #8) — *Call the installed system Mori, including on the disk*. Twelve user-visible literals
  named Cutefish, in the strings a person reads while deciding to overwrite a disk. Two of them are not
  prose: the filesystem label and the GPT partition name for `/`. Both were checked before being renamed —
  `plan::fstab()` writes `UUID=` entries and the partition scan in `layout.cpp` matches on mount point and
  filesystem type, so no later boot depends on the string. The `cutefish::` namespace, the D-Bus names and
  the configuration paths were deliberately left alone.

Measured consequence of that commit, on the installed disk: `findfs LABEL=Mori` → `/dev/vda2`, and
`lsblk` → `vda2 23.5G ext4 Mori /`. The label is the one thing about an installation a person meets again
later in their own file manager, and it says Mori.

## 3. Driving it with nobody at the screen

This host can boot a VM and cannot show one: no `/dev/kvm`, no display, one serial port. The installer has
no command line, and it is not being given one — the daemon is the product, so the harness became a client
of it:

| script | what it does |
| --- | --- |
| `scripts/vm/install-in-guest.sh` | a D-Bus client: reads `GetDisks`, probes `checkOptions()` twice, calls `Install`, watches `Running` and captures `Progress`/`Finished` off the bus, then reads the target partition back |
| `scripts/vm/install-from-live.sh` | host side: boots the live image, runs the above against a chosen disposable disk, collects the log through the 9p share |
| `scripts/vm/probe-install-call.sh` | sends the same options in four different encodings and records what the shipped daemon answers |
| `scripts/vm/inspect-installed.sh` | reads the installed system back from a second live boot, and makes it reachable (§5) |
| `scripts/vm/test-install-harness.sh` | the harness's own self-test, in four modes against a stand-in service |

### 3.1 The encoding, which was wrong until it was measured

The first install attempt died before it wrote anything:

```
19:31:14 GetDisks: aa{sv} 1 4 "model" s "0x1af4" "path" s "/dev/vda" "removable" b false "size" t 25769803776
19:31:14 installer offers /dev/vda
19:31:14 probe bad disk: Call failed: Incomplete options
19:31:14 MORI_INSTALL_FAILED the options did not arrive as a dictionary of strings
```

`probe-install-call.sh` settled it against the daemon the image ships
(`/data/mori-p4/vm/mori-live3-20261226T193323Z-16895.out`):

| spelling sent | daemon's answer |
| --- | --- |
| `a{sv} N key v s value` | `Incomplete options` — the service read **no** options |
| `a{sv} N s key v s value` | `Failed to create bus message: Invalid argument` — never left the client |
| `a{sv} N key s value` | `Not a disk the system can be installed on: /dev/mori-not-a-disk` |
| `gdbus`, real `a{sv}` GVariant | the same refusal, same wording |

`busctl` already boxes each element in the variant that `{sv}` asks for; writing `v` again puts a variant
inside a variant, and `QDBusMessage::read(QVariantMap)` takes nothing from it. The script had been sending
that form, and an earlier private-bus test had certified it because it "reached the bus". Reaching the bus
is not the standard — the service's own answer is, and the harness's python stand-in cannot supply it:
`oracle` mode measures that the stub accepts **both** spellings (12 of 12 values arrive as strings either
way), because dbus-python flattens the double boxing. That is why the encoding proof lives in
`probe-install-call.sh` and not in the self-test.

`options()` now sends seven keys in the spelling that works, and `call()` passes
`--timeout=${BUS_TIMEOUT:-300}`, because the service answers from inside an asynchronous polkit check and
busctl's own default is 25 seconds.

### 3.2 The two probes

Both are read-only and both are answered before polkit:

1. a disk that cannot exist must be refused **by name** — `Not a disk the system can be installed on:
   /dev/mori-not-a-disk` — which is simultaneously the proof that the string arrived intact;
2. the username `root` must be refused *after* the disk lookup passed — `Not a user name that can be
   used: root` — which is the proof `checkOptions()` read the rest of the dictionary.

A run that gets both answers then calls `Install`, and nothing in the harness guesses at that point.

## 4. The installation

Run `20261226T193632Z-17017` on the live image, onto a 25 GiB disposable qcow2:

```
19:36:37 probe 1 ok, the disk string arrived intact
19:36:37 probe 2 ok, checkOptions accepted the disk and refused the account
19:36:38 Install:            (no error)
19:36:54 … 19:47:56          progress, from lsblk to update-initramfs
```

`Install` was accepted with `MORI_POLKIT_TEST_OVERRIDE` unset and `MORI_INSTALL_BLOCKED_POLKIT` never
printed, so **polkit allowed the active local root session** — `daemon/org.cutefish.installer.policy:9,15`,
action `org.cutefish.installer.install`, `<allow_active>yes</allow_active>` — and no temporary rule was
written on any run in this phase.

Progress, as it reached the console: `lsblk`, the `unsquashfs` percentages, `chroot
/run/cutefish-installer/target chpasswd` (19:40:09), then the live-system removal, then the bootloader. The
target's own apt history records the purge exactly as the product does it:

```
Start-Date: 2026-12-26  19:40:22
Commandline: apt-get --yes --autoremove purge cutefish-installer live-boot live-boot-initramfs-tools
             live-config live-config-systemd live-tools
End-Date: 2026-12-26  19:40:40
```

`plan::livePackages()` (`daemon/plan.cpp:182-189`) also names `live-boot-doc`, `live-config-doc`,
`live-task-localisation`, `live-task-recommended`, `calamares` and `calamares-settings-debian`; the ones
that were installed on this image are the six above. **The installer removed itself from the system it
installed** — `dpkg -l cutefish-installer` on the installed system returns no entry at all, not even `rc`.

### 4.1 It completed, and the harness was not watching

The console's last line is timestamped 19:47:56, mid-`update-initramfs`, and the host log ends
`!! no exit marker within 2400s`. So the run has no `MORI_INSTALL_SUCCESS` line, and this document does not
pretend otherwise. What replaces it is the installer's own record, read off the installed system
(`mori-inst4`, `/data/mori-p4/vm/mori-inst4-20261226T223744Z-70091.out`):

```
/var/log/installer/cutefish-installer.log: 385 lines, 600 12615 2026-12-26 19:48:04.673292336 +0000
$ chroot /run/cutefish-installer/target grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=debian --recheck --force-extra-removable
Installation finished. No error reported.
$ chroot /run/cutefish-installer/target update-grub
Found linux image: /boot/vmlinuz-6.12.122+deb13-amd64
Found initrd image: /boot/initrd.img-6.12.122+deb13-amd64
$ chroot /run/cutefish-installer/target update-initramfs -u -k all
update-initramfs: Generating /boot/initrd.img-6.12.122+deb13-amd64
```

`copyLog()` is `installjob.cpp:567-575`, and it is called at `installjob.cpp:140`, after
`update-initramfs` returns and one statement before the final `sync`. A log written to the target at
19:48:04 therefore means the job reached its last two steps **eight seconds after the console went quiet**.
The same boot counted the package database from the inside: `dpkg -l` → 978 `ii`, and no line whose status
is not `ii`.

Two things follow. The installation is a success on the installed system's own evidence, not on a live boot.
And the marker-based design of this harness was inadequate: a client that watches a bus can lose the bus
while the service finishes. `inspect-installed.sh` now reads the `/var/log/installer/` path too — the first
version of it looked only at `/var/log/cutefish-installer.log` and reported `absent` for an installation
that had completed, which is the kind of harness bug that manufactures a false finding.

## 5. What the installed system says about the installer

| observation | measured | reading |
| --- | --- | --- |
| it boots on its own | `BdsDxe: starting Boot0008 "debian" from HD(1,GPT,…)/\EFI\debian\shimx64.efi`, then `Mori: clean, 59785/1540096 files`, then `mori@mori-vm:` | the write is complete enough to boot without the DVD, which is the requirement |
| ESP contents | `\EFI\BOOT\{BOOTX64,fbx64,grubx64,mmx64}.efi`, `\EFI\debian\{BOOTX64.CSV,…}` | `--force-extra-removable` (`installjob.cpp:504`) duplicated the fallback path |
| **the bootloader id is still `debian`** | `installjob.cpp:499`: `"--bootloader-id=debian"` | PR #8 renamed twelve literals including the partition label, and missed the one the firmware menu displays. Not patched here: changing it changes what an existing installation boots from, and that needs its own install run |
| no serial console in the installed system | all three `linux` lines of the installer-written `grub.cfg` carry `quiet loglevel=3 splash plymouth.force-scale=1` and **no `console=`**; `sshd: not-found, not installed` | the installer copies Debian's stock `/etc/default/grub`, so an installed Mori system is silent on the only port this host has. Real machines have screens; the finding is that the installed system offers no out-of-band way in, which is a support decision for the owner rather than a bug |
| the account and hostname it created | `mori uid=1000 shell=/bin/bash`, hostname `mori-vm`, groups `mori adm cdrom sudo audio dip video plugdev netdev scanner bluetooth lpadmin` | `plan.cpp` group list plus the sudo group; what the harness asked for |
| its fstab | `UUID=7d5fc60c-126c-4fe8-9ba0-4374d9a059e9 / ext4 defaults,noatime 0 1`, `UUID=7494-DB40 /boot/efi vfat umask=0077,nofail 0 0` | UUID-based, as §2's label analysis predicted |
| identity of the result | `/etc/os-release` → `ID=mori`, `PRETTY_NAME="Mori OS 1.1 (trixie)"`; `/etc/mori-release` absent; getty banner `Debian GNU/Linux 13 mori-vm`; 17 `cutefish-*` and 6 `mori-*` packages | the installer is not the place the remaining name debt lives — it is in the package set and in base-files' banner |

## 6. Defects found in the product by installing with it

Ordered by what a user would feel, not by code size. **None of these was fixed in this phase**, because each
one is a change to shipped behaviour that needs a build and an install to prove, and this phase's
instruction was to complete the ISO and its validation first.

1. **An unreadable option dictionary is reported as a bad form.** `daemon/installerservice.cpp:137` is
   `call.read(map);` with the return value discarded, and the next statement turns the empty map into
   `Incomplete options`. A caller that marshalled `a{sv}` wrongly and a user who left a field blank produce
   the same message. The GUI cannot hit it; every other client does, immediately. *Severity: the reason the
   first install attempt failed, and it gave no clue.*
2. **`--bootloader-id=debian`** (`installjob.cpp:499`). The firmware entry and the EFI directory of every
   installed Mori system say `debian`. *Severity: identity, visible in the firmware menu.*
3. **No console on the installed kernel command line, and no sshd.** A freshly installed system is
   unreachable from a headless host by design. *Severity: support and validation, not function.*
4. **The installer writes its log to `/var/log/installer/` and nothing reads it back.** It is mode 0600, so
   a non-root user cannot read the reason their install failed. *Severity: minor; it did cost this phase a
   wrong conclusion (§4.1).*
5. **`allow_active = yes` for the install action** (`org.cutefish.installer.policy:15`), with
   `partitioning` empty meaning "erase the whole disk". Any active local session — not only root — can wipe
   a disk without authentication. That is upstream installer convention (the person at the machine is
   assumed to be the authority), and it is why the GUI asks for an explicit confirmation, but it belongs in
   the security review rather than being left implicit. *Severity: by-design, worth a decision.*

## 7. Harness facts worth repeating, because they are how §4 was reached

- `busctl` does not length-prefix strings, and an option value must go into a bash array rather than
  through a command substitution, or `Mori Tester` becomes two bus arguments.
- The service replies to `Install` *before* `start()` sets `Running`, so "not running" only means finished
  once it has been seen running — `install-in-guest.sh` tracks `seen` rather than trusting the property.
- Progress and `Finished` are signals and `busctl` has no signal-wait verb worth relying on, so the bus is
  monitored in the background (`busctl --no-pager monitor`) and the poll loop does the waiting.
- A `Running` that was never seen true within 90 seconds is reported as such and the decision is left to
  the disk, because a marker line that a hung installer prints anyway is worse than no marker.
- `test-install-harness.sh` passes in four modes — `ok` 6 checks, `incomplete` 3, `nooffer` 3, `oracle` 3 —
  and the `ok` mode's own last step still fails on purpose (`no installed system: the disk carries no
  partition labelled Mori`), because a stand-in service that is not installing must not appear to install.

## 8. What remains for the installer

1. Items 1 and 2 of §6 as product changes, each needing a rebuild and a second installation run.
2. The package, binary and D-Bus names (`PHASE4-PACKAGING-INDEPENDENCE.md`), which is a rename with a
   compatibility window and not this phase's call.
3. Whether an installed system should ship a console or a reachable service (§6.3) — owner decision.
4. `mori-installer#4` and `#1` are open and are not install-blocking; see `PR-TRIAGE.md`.

What is *not* remaining: the question of whether Mori's installer can install Mori. It did, onto a
disposable virtual disk, and the result booted, logged in, and passed eleven of twelve journeys plus restart
and shutdown (`PHASE4-VM-VALIDATION.md` §10, §11).
