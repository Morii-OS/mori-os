# Phase 4 — VM validation

Milestone M7. This document states what was validated, on what, and — equally important — what
**cannot** be validated on this host and therefore remains open. Results are appended as runs
finish. A section that has no numbers in it has not been run; nothing here is a projection of
what a run would show.

## 1. What kind of virtual machine this is

Measured on the build host before any VM was created:

| fact | value | consequence |
| --- | --- | --- |
| `/dev/kvm` | absent | no hardware virtualisation |
| `grep -c -E '(vmx\|svm)' /proc/cpuinfo` | `0` | the CPU exposes no virtualisation extension |
| `grep hypervisor /proc/cpuinfo` | present | this host is itself a guest, with no nesting exposed |
| QEMU | `1:6.2+dfsg-2ubuntu6.32`, `qemu-system-x86_64` | TCG software emulation only |
| OVMF | `OVMF_CODE.fd`, `OVMF_VARS.fd`, `OVMF_CODE.secboot.fd` present | the UEFI boot path can be tested |
| loop devices | `losetup -f --show F` → `failed to set up loop device: No such file or directory`; `modprobe loop` → `Module loop not found` | an ISO or qcow2 cannot be attached to the host and inspected from outside |

**Everything in this phase therefore runs under TCG.** That has to be said on every artifact it
produces: a boot that takes eleven minutes under TCG says nothing about the same image on real
hardware, and a wall-clock time measured here is a measurement of the emulator. What TCG *does*
prove is real — the image, the bootloader, the kernel, the initramfs, systemd, the display
manager, the D-Bus services and the compositor all executed. What it cannot prove is anything
about GPU drivers or acceleration, so **no hardware validation is claimed from these runs**.

The loop-device limit has a second consequence. The installed system's contents cannot be
verified by mounting its disk from the host — `fsck`, `kpartx`, `parted` and `qemu-nbd` all need
a block device this kernel will not provide. What the installed system contains is established by
**booting it and asking it**, from inside the guest.

## 2. Tooling, and the defects found in it before it was trusted

Two scripts, both under `/data/mori-p4/vm`, both refusing to touch anything outside that
directory:

- `make-disk.sh PATH [SIZE]` — creates a disposable qcow2 (sparse, so a 24 GB virtual disk costs
  what the guest writes). Guards verified by running them:
  `make-disk.sh /root/p4/accident.qcow2 1G` → `refusing to create a disk outside
  /data/mori-p4/vm`, exit 1, and **no file created**;
  `make-disk.sh …/probe.iso 1G` → `that looks like an image, not a disk`, exit 1.
- `boot-iso.sh IMAGE DISK [SECONDS]` — TCG (`-machine q35,accel=tcg -cpu max -smp 4 -m 3072`),
  serial console to a file, a QEMU monitor socket, a virtio-9p share for getting artifacts out of
  the guest, `-no-reboot`, and `UEFI=1` to switch from SeaBIOS to OVMF. `USE_GL=1` selects
  `-display egl-headless -device virtio-vga-gl`, which is what makes a Wayland session possible
  with nobody at the machine.

`boot-iso.sh` had a bug that `bash -n` did not catch and a real boot would have:

```
echo "== booting $image under $( [[ ${UEFI:-0}] == 1 ] && echo UEFI || echo BIOS ), …"
                                         # ^ missing brace
```

A malformed command substitution inside an argument is not parsed until the line runs, so the
script passed its usage check, passed its argument checks, and died at the moment of booting.
Reproduced, then rewritten as an `if`. Both boot paths were then **smoke-tested for real** against
a 64 MB qcow2 and a file that is not an ISO: BIOS run and UEFI run each started QEMU, created the
serial log, copied `smokeuefi-ovmf-vars.fd` (131 072 bytes) and exited 124 when the timeout fired.
That proves the plumbing — arguments, firmware paths, logging, timeout — and proves nothing about
an image, which is the point of a smoke test.

### Getting a boot log at all

The image's kernel command line comes from `lb config --bootappend-live` in `iso/build.sh`, which
sets `boot=live components quiet loglevel=3 splash …` and no serial console. A serial log is
therefore only produced if the image also exports one, so the validation build adds
`LB_LINUX_CONSOLE="tty0 ttyS0,115200n8"` to the environment `lb config` reads. This is recorded
here rather than buried in a build log because it makes the difference between "the boot was
silent" and "the boot was captured".

## 3. Gate D — the fourteen journeys

Each journey is executed inside the guest from a scripted root shell over the serial console, and
the evidence is the transcript plus the command's own exit status. A journey is marked passed only
with output that shows it: **nothing is inferred from a UI being present, and nothing is claimed
because a package is installed.**

| # | journey | what will be run |
| --- | --- | --- |
| 1 | boot | image reaches a login prompt; `systemctl is-system-running`, failed-unit list |
| 2 | login | greeter starts a session; `loginctl` shows the session and its class/type |
| 3 | launcher | the app list is populated from `.desktop` files the image installs |
| 4 | launch an app | start a Mori application, assert its window/process and that it exits cleanly |
| 5 | window management | move/resize/maximize through the compositor's own interface |
| 6 | workspaces | switch workspace, assert a window follows or stays as designed |
| 7 | network | DHCP address, DNS resolution, an HTTPS request from the guest |
| 8 | audio | PipeWire daemon up, a sink exists, a sample plays without error |
| 9 | files | Mori Files opens the home directory and lists a known file |
| 10 | desktop settings | change accent and dark mode in Settings, assert the setting service records it |
| 11 | install / update a package | `apt-get install` from the Mori archive inside the guest, then remove |
| 12 | logout | session ends, greeter returns |
| 13 | restart | `systemctl reboot` and the guest comes back |
| 14 | shutdown | `systemctl poweroff` and QEMU exits |

Journeys 5 and 6 depend on driving the compositor's Wayland interface from a script; if that
cannot be automated reliably under TCG, the journey is reported as **not validated** with the
reason, not as passed.

## 4. Installation validation

The installer is tested against a **disposable qcow2 only**, created by `make-disk.sh`, never a
host partition, never a loop device, never a real disk. The sequence is: boot the live image, run
the installer to completion against the virtual disk, shut down, boot the installed disk, and run
§3's journeys against the installed system rather than the live one. If a step fails, the failure
is recorded and fixed and the run is repeated; `PHASE4-IMPLEMENTATION-LOG.md` carries the attempts
in order.

### Driving the installer with nobody at the screen

Mori's installer has no command line, and it is not being given one: the daemon is the product and
the GUI is one of its clients. `scripts/vm/install-in-guest.sh` is therefore a client of the real
interface — `org.cutefish.Installer` at `/org/cutefish/Installer`, methods `GetDisks`, `Install`,
property `Running`, signals `Progress` and `Finished` — driven over `busctl` from the serial
console.

Two things had to be established before a boot was spent on it.

**The encoding.** An `a{sv}` argument in `busctl` is written `key v s value`: the entry count first,
then each key, then `v` introducing the variant and its signature. Proven against a private bus
with the wrong spellings first, because a check that cannot fail is not evidence:

| spelling | result |
| --- | --- |
| `1 s 4 disk s 3 vda` (length-prefixed strings) | `Failed to create bus message: Invalid argument` |
| `1 disk s vda` (variant without its signature) | `Failed to create bus message: Invalid argument` |
| `disk v s vda` (no entry count) | `Failed to parse 'disk' number of array entries` |
| `a{sq}` instead of `a{sv}` | `Too many parameters for signature` |
| `1 disk v s vda` | reached the bus — the form the script uses |

Strings are not length-prefixed in `busctl`, which is a guess worth having measured, and the
option values go into a bash array rather than through a command substitution, because a
substitution would split `Mori Tester` into two bus arguments.

**The service's answer.** `checkOptions()` runs before polkit and before anything is written, so the
script asks it two questions it already knows the answers to: a disk that cannot exist must come
back `Not a disk the system can be installed on: /dev/mori-not-a-disk` — which is also the proof the
string arrived intact — and the username `root` must come back `Not a user name that can be used:
root` after the disk lookup has passed. Neither changes anything on the disk.

`scripts/vm/test-install-harness.sh` runs that against `scripts/vm/fake-installer-service.py`, a
stand-in that speaks the same interface, in three modes. All three pass:

```
ok        probe 1 ok / probe 2 ok / 21 option values arrived as strings across three calls
          / the Finished signal was captured from the bus / the real Install call was made
          / it stopped at the disk, where a test with no real install must stop
incomplete  the harness exited non-zero / blamed the encoding, not the installer / never reached the
            real install
nooffer     the harness exited non-zero / stopped on an unoffered disk / no Install call was made
```

The last mode is the one that keeps the first honest: `ok` also failed at the final step — no
partition labelled `Mori`, because nothing was really installed — and says so. What is still
unproven is what only a boot can prove: that the real daemon accepts the call from a console
session (polkit's `allow_active` for this action has not been exercised from a serial console, and
the script stops with `MORI_INSTALL_BLOCKED_POLKIT` rather than touching polkit unless
`MORI_POLKIT_TEST_OVERRIDE=1` says to, in which case the run used a test override and every report
about it has to say so), and that the install actually completes.

## 5. Run 1 — the delivered image, booted, and what it actually did

### 5.1 The image and the machine

| fact | value |
| --- | --- |
| image | `mori-os-validation.iso`, build `20261226140957`, 1,667,891,200 bytes |
| SHA-256 | `ef6225890840a8b718f828245a37167b59e98fa7c75973afda8ba3740e0b584b` (verified with `sha256sum -c` before and after the run; archived at `/root/p4/archives/iso-20261226140957/`) |
| boot mode | UEFI (OVMF `OVMF_CODE.fd` + a per-VM `OVMF_VARS.fd`), `-machine q35,accel=tcg -cpu max -smp 4 -m 3072`, `-cdrom` the image, virtio-net user-mode with a 9p share `morishare` |
| console | `-serial unix:` held by `serial-drive.py`; transcript `/data/mori-p4/vm/mori-live-serial.log`, 197,166 bytes, 3,695 lines |
| window | `NAME=mori-live … boot-iso.sh … 5400`; the serial driver connected at `2026-12-26T16:10:26+0000` and the run ended `== qemu exited 124 after 5400s window` — this host's timeout, because the machine was healthy and there was no reason to stop it |
| kernel | `Linux mori 6.12.122+deb13-amd64 #1 SMP PREEMPT_DYNAMIC Debian 6.12.122-1 (2026-12-15) x86_64` |

**Every number in this section is a TCG number.** The image reached `mori login:` on the serial
console and a guest script was answering commands there by 16:16, under six minutes of software CPU
emulation after the serial driver connected. That is a statement about this emulator, not about a
laptop; nothing here measures real hardware, GPU acceleration or boot time as a person would
experience it, and §1 is the authority on why not.

What is genuinely established by these bytes: the isolinux/GRUB UEFI path, the kernel, the initramfs,
live-boot finding and mounting the hybrid ISO, systemd reaching multi-user, the display manager
starting a session for the live user, the compositor coming up headless, and Mori's D-Bus services
answering on that session bus.

### 5.2 Gate D, first measurement — 8 ok, 3 fail, 1 blocked of 12

Run `20261226T165550Z-318006`: script `/data/mori-p4/logs/vm-journeys-live-2.log`, collected output
`/data/mori-p4/vm/mori-live-20261226T165550Z-318006.out` (71 lines), guest exit `MORI_EXIT_0`. The
twelve journeys that a guest can observe; restart and shutdown are in §7, not here.

| journey | verdict | the output that decided it |
| --- | --- | --- |
| boot | **fail** | `os-release: id=debian name=Debian GNU/Linux /usr/lib: id=mori` — but `reached multi-user.target: running`, `failed units: 0` |
| login | ok | live user `mori`, uid 1000; `display manager: active (enabled)`; compositor pid 2577 owned by `mori` |
| launcher | ok | 14 Mori `.desktop` entries, `entries naming a program that is not installed: 0`; Launchpad toggle moved the window count 3 → 4 → 3 |
| launch-app | ok | `window 6\|cutefish-calculator\|372,102,280,503\|normal\|true`, process pid 3649 |
| window-management | **fail** | `calls returned: move=Too many parameters for signature. snap=Too many parameters for signature. min=b true restore=b true` |
| workspaces | blocked | `names mentioning workspace/desktop/virtual: 0` from the compositor's own introspection — the product does not implement it, so it is a known issue and not a pass |
| network | ok | DNS resolved `deb.debian.org`, `https status: 200`, NetworkManager active |
| audio | ok | pipewire pid 1302 owned by `mori`, one `Audio/Sink` node (`auto_null`), `/proc/asound/cards` = `--- no soundcards ---` (emulated machine has none) |
| files | ok | write/read round trip in `/home/mori` as `mori`; `/usr/bin/cutefish-filemanager` present; udisks2 answered `Version s "2.10.1"` |
| desktop-settings | ok | NightLight `b false` → `setEnabled(true)` → `b true` → `b false`, through `org.cutefish.Services/NightLight` |
| package-install | **fail** | `state before: s "up-to-date", state after: s "up-to-date"` — see §5.4: the runner compared against `up to date`, which is a string the service never emits |
| logout | ok | `compositor was 2577, is now 4959`; display manager still active; 6 sessions listed |

### 5.3 The failure that was the product

`boot` failed because the image identified itself as Debian to everything that reads `/etc` first.
`os-release(5)` specifies `/etc/os-release` ahead of `/usr/lib/os-release`, and this package diverted
only the `/usr/lib` one. Consequence on a running Mori system: `lsb_release`, `systemd-detect-virt`,
and an installer's own "what am I installing onto" question all answered *Debian*. The package
description had promised the `/etc` link all along. Fixed in `mori-packaging` (the preinst now loops
`/usr/lib/os-release /etc/os-release`); verified against the ISO's own target system at §6.

### 5.4 Two failures that were the measurement, not the machine

Both had to be proven before being believed, because the easy reading of run 1 is "Mori's window
manager and software updater are broken", and neither is.

**`window-management`.** `busctl` takes *one* signature argument for a method call —
`MoveWindow tii "$wid" x y`, not `MoveWindow t i i …`. The runner was passing three, so the bus
rejected the call before it reached the compositor; `MinimizeWindow` and `RestoreWindow`, written
correctly, both answered `b true`. Fixed in `d3c7217`, which also replaced the introspection parse —
it had been reading busctl's *escaped* output, where every `<method name=…">` is quoted, so
`Dock`'s method list came back empty and the journey's interface table was built on nothing. The
unescaped-XML parser is proved against busctl-shaped input including an error reply, which must yield
no methods at all.

**`package-install`.** The verdict compared the reported state with `"up to date"`. Mori's own
`SoftwareUpdate::stateName()` (`mori-core/cutefish-services/softwareupdate/softwareupdate.cpp:221-238`)
emits `unknown checking up-to-date restart available updating error`. The service was answering
`checking` ×6 and then `up-to-date` — the journey passed its own test and was graded a failure for
want of the right word. Fixed in `ba22c6f`, which reads the states from that switch and also records
the backend evidence.

A finding made in the same pass was **withdrawn** after it was checked rather than repeated
(`764a13d`): an earlier probe concluded the image shipped no PackageKit backend. `packagekit` 1.3.1
has no `DefaultBackend` property at all, and the probe looked in the wrong directory. The image does
carry `libpk_backend_apt.so` (`/data/mori-p4/vm/iso-check/rootfs-listing.txt:18710`). What is
actually absent is `packagekit-tools`, so there is no `pkcon` command-line installer — recorded as a
known issue, not papered over.

### 5.5 The harness bug that could have hidden everything

`expect_re` in `scripts/vm/guest-run.sh` waited with `tail | tr | grep -q` under `set -o pipefail`.
When a marker *is* found, `grep -q` exits, the writers die of `SIGPIPE`, and the pipeline reports
failure — so a guest that answered was reported as a guest that never answered, on any transcript
long enough to exceed the pipe buffer. Reproduced on the real transcript as it stood at that point —
181,901 bytes (`rc=141`, `PIPESTATUS=0 141 0`) — and on a 2.3 MB file, and *not* reproducible on a
118 KB one, which is why the diagnosis was not accepted until it had been seen. Replaced with
`grep -c` in `d3c7217`;
`scripts/vm/test-guest-run.sh` gained a `longlog` case that seeds a 2.1 MB transcript with the waited
marker near the front. Result **17 passed, 0 failed**; against the previous version of the runner the
same suite gives **15 passed, 2 failed** — `FAIL the mount answer was missed in a large transcript` —
while the fixed runner reaches `MORI_EXIT_0` over 2,132,546 bytes.

### 5.6 The control that keeps these verdicts honest

`scripts/vm/guest-journeys.sh` was run on this host, which is not Mori and has no Mori session, and
must not be able to pass there. Seven runs: `/data/mori-p4/logs/journeys-negative-control-{2..8}.log`.
Not one journey has ever passed on a non-Mori machine: run 2 gave `0 ok, 8 fail, 4 blocked`, and every
run since the interface fixes has given `0 ok, 9 fail, 3 blocked` of 12 — including `network`, which
resolved DNS and got `https 200` and still failed, because NetworkManager was inactive. A runner that
reports 8 ok on a Mori machine and 0 ok on a non-Mori one is measuring the machine.

## 6. What the fixes were verified against

A correction to a maintainer script is not verified by reading it. Both halves of the `/etc/os-release`
work were tested on **the ISO's own target system** — the live-build chroot at
`/root/p4/tmp/isobuild/iso/chroot`, 981 dpkg entries, the exact tree the image is assembled from.

That tree is also where the second defect showed up, and it is the reason the rebuilt image took a
third attempt. Building the image with the first `/etc/os-release` fix (packages from build
`20261226174804`) failed outright at 18:01:47 with `build.sh exited 123`:

```
dpkg-divert: error: 'diversion of /etc/os-release to /etc/os-release.debian by mori-release'
              clashes with 'local diversion of /etc/os-release to /etc/os-release.debootstrap'
dpkg: error processing archive .../740-mori-release_..._all.deb (--unpack):
 new mori-release package pre-installation script subprocess returned error exit status 2
dpkg-divert: error: mismatch on divert-to      <- and the same fault again, in postrm, while cleaning up
```

A debootstrap/live-build tree diverts `/etc/os-release` *itself*, and `dpkg-divert` refuses a second
record for one path. The chroot upgrade test could not have found this: the archive it installs into
has no foreign diversion. The clash only exists on the systems this package most needs to work on —
which is a way of saying the image build was doing its job.

The correction (`mori-packaging` `e130907`, built as `+ci20261226180943`): the preinst reads the
existing record and acts on whose it is — ours (nothing to do), `cutefish-release`'s (take it over,
as the rename handover requires), somebody else's (leave it alone); the package ships **nothing under
/etc**, because with a foreign diversion in force `dpkg` would install Mori's symlink under the
diverted name where nobody reads it, and without one it would collide with base-files; the postinst
writes the link and keeps any real file it displaces; the postrm removes only diversions it owns and
undoes only a link it wrote.

Measured in that chroot, in order:

| step | result |
| --- | --- |
| the preinst as it was at `63b7212`, run against this tree — **the negative control** | `dpkg-divert: error: … clashes with 'local diversion …'`, `rc=2`, and a `/usr/lib` diversion left behind |
| the same script, new version, same state | `mori-release: leaving the existing diversion of /etc/os-release alone (local diversion of /etc/os-release to /etc/os-release.debootstrap)`, `rc=0` |
| `dpkg -i mori-release_1.1+git20261226180937.b82ea39+ci20261226180943_all.deb` | `ii`; `/etc/os-release -> /usr/lib/os-release`; `. /etc/os-release` gives `ID=mori NAME=Mori OS PRETTY=Mori OS 1.1 (trixie)`; the Debian file kept as `/etc/os-release.debian`; the foreign diversion still present and untouched |
| contents of the built package | `./usr/lib/os-release` and documentation only — no `/etc` payload |
| `dpkg --force-depends -r mori-release` | `Removing 'diversion of /usr/lib/os-release … by mori-release'`, `mori-release: restored the /etc/os-release this system had before this package`, `ID=debian` again, no error |
| a **base-files reinstall** over the installed package (earlier probe, same tree) | the Mori link survives; this is also how it was established that base-files ships `/etc/os-release` as a symlink to `../usr/lib/os-release`, which is why diverting `/usr/lib` carries the `/etc` path on a normal Debian system |

## 7. Restart and shutdown: not measured, and no longer claimed

`guest-journeys.sh` used to print `GATE_D_HOST_OBSERVED restart shutdown` — unconditionally, from
inside the guest, before either journey had been run at all. A machine cannot report its own power off
and be believed, and a line that states its own result is not a check. It now prints
`GATE_D_POWER not-measured-here see scripts/vm/power-journeys.sh` (mori-os `48e1c9e`).

`scripts/vm/power-journeys.sh` asks for the action through the product's own interface —
`reboot` and `powerOff` on `org.cutefish.Session /Session`, the calls the shell's power menu makes —
and then judges only from what this host can see: the bytes that reach the console after the request,
whether the QEMU process is still there, and the exit code the boot driver recorded. A restart is a
second firmware banner (`BdsDxe: … Boot0001`) from the **same** process, so that journey boots the
machine with `NO_REBOOT=0`; where `-no-reboot` is in force the script reports `blocked` and names the
configuration instead of dressing an exit up as a reboot. A shutdown counts only if QEMU stopped on
the guest's own account — exit code 124 is this host's timeout, and is a fail.

`scripts/vm/test-power-harness.sh` drives those two observations against synthetic machines:
**12 passed, 0 failed**, six of them cases that exist to be wrong in the opposite direction — a banner
left by the first boot must not satisfy a restart; a machine that vanished with no `-no-reboot` to
blame is not a restart; a machine still running at the deadline, a machine killed by the timeout, and a
machine that came back up are all failures of the shutdown journey.

**No restart or shutdown has been observed on a real Mori boot yet.** Until one is, Gate D stands at
twelve journeys measured, two not.

## 8. What is still open, and what this does not license anyone to say

1. Run 2 of the whole sequence on the image that carries the `/etc/os-release` fix (build
   `20261226180943`), where `boot` must pass on its own terms rather than being explained.
2. `scripts/vm/install-in-guest.sh` against a disposable qcow2. **No installation has ever been run
   on a real Mori guest** — the harness is proven against a stand-in service in three modes, and if
   polkit refuses the call from a serial console the run will say `MORI_INSTALL_BLOCKED_POLKIT`, which
   is a finding about the product, not something to work around silently.
3. Booting the installed disk (`BOOT_ORDER=c`) and running §5.2's journeys there, not on the live
   medium.
4. The restart and shutdown journeys, for real.

Until 2 and 3 have happened, **Phase 4 is not VM-validated**, and no artifact from this host should be
described as such. What is established so far is that a Mori ISO built here boots, logs in, runs the
compositor and answers its own interfaces — and that two defects in the product, one of which broke
the image build, were found by doing it rather than by reading the specifications.
