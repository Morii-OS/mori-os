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

**The encoding.** This paragraph was wrong when it was written, and the correction is the most
important harness finding of the phase, so the original claim is left here rather than quietly
edited out. The table below was measured against a private bus and a stand-in service, and it said:

| spelling | result against the stand-in |
| --- | --- |
| `1 s 4 disk s 3 vda` (length-prefixed strings) | `Failed to create bus message: Invalid argument` |
| `1 disk s vda` (variant without its signature) | `Failed to create bus message: Invalid argument` |
| `disk v s vda` (no entry count) | `Failed to parse 'disk' number of array entries` |
| `a{sq}` instead of `a{sv}` | `Too many parameters for signature` |
| `1 disk v s vda` | reached the bus — **the conclusion drawn from this was wrong** |

The conclusion drawn was that a call which reached the bus was correctly encoded. It was not.
`busctl` already boxes each element in the variant the `a{sv}` signature asks for, so the extra `v`
produced a variant containing a variant: the message was well-formed enough to send, and
unreadable enough that Qt deserialised nothing from it. The stand-in could not see the difference
because dbus-python flattens it — §9.2 measures that, in `oracle` mode of
`scripts/vm/test-install-harness.sh`. "It reached the bus" is the weakest possible proof of an
encoding, and it was the only one this section had.

Strings are not length-prefixed in `busctl`, which was a guess worth having measured, and the option
values go into a bash array rather than through a command substitution, because a substitution would
split `Mori Tester` into two bus arguments. Both still hold; neither was ever in doubt in a real run.


**The service's answer.** `checkOptions()` runs before polkit and before anything is written, so the
script asks it two questions it already knows the answers to: a disk that cannot exist must come
back `Not a disk the system can be installed on: /dev/mori-not-a-disk` — which is also the proof the
string arrived intact — and the username `root` must come back `Not a user name that can be used:
root` after the disk lookup has passed. Neither changes anything on the disk.

`scripts/vm/test-install-harness.sh` runs that against `scripts/vm/fake-installer-service.py`, a
stand-in that speaks the same interface, in four modes. All four pass — 6, 3, 3 and 3 checks:

```
ok        probe 1 ok / probe 2 ok / 21 option values arrived as strings across three calls
          / the Finished signal was captured from the bus / the real Install call was made
          / it stopped at the disk, where a test with no real install must stop
incomplete  the harness exited non-zero / blamed the encoding, not the installer / never reached the
            real install
nooffer     the harness exited non-zero / stopped on an unoffered disk / no Install call was made
oracle      the stub read the plain spelling / the stub read the mangled spelling too, so it cannot
            discriminate a double-boxed variant / all 12 values of both calls arrived as strings
```

The last mode is new, and it exists to limit what the first three may be said to prove. It sends the
stub the two spellings that differ only in variant nesting and measures that the stub answers both
the same way; the real service answers one of them `Incomplete options`. So a passing `ok` run says
the script reaches the bus, waits for the right signal and stops at the right errors — it says
nothing about whether Qt can read the dictionary, and that half is proved only against the shipped
daemon (§9.2).

The `ok` mode also failed at its final step — no partition labelled `Mori`, because nothing was
really installed — and says so, which is what keeps it honest. What only a boot can prove was
unproven when this section was written: that the real daemon accepts the call from a console session
(polkit's `allow_active` for this action, with `MORI_POLKIT_TEST_OVERRIDE` left unset) and that the
install actually completes. Both are now measured in §9, and the answer to the first is yes.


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
while the fixed runner reaches `MORI_EXIT_0` over 2,132,546 bytes. (Those are the counts as of that run;
the suite now stands at 26 cases and is reported in section 5.7, along with a control-selection fault
found in it later.)

### 5.6 The control that keeps these verdicts honest

`scripts/vm/guest-journeys.sh` was run on this host, which is not Mori and has no Mori session, and
must not be able to pass there. Seven runs: `/data/mori-p4/logs/journeys-negative-control-{2..8}.log`.
Not one journey has ever passed on a non-Mori machine: run 2 gave `0 ok, 8 fail, 4 blocked`, and every
run since the interface fixes has given `0 ok, 9 fail, 3 blocked` of 12 — including `network`, which
resolved DNS and got `https 200` and still failed, because NetworkManager was inactive. A runner that
reports 8 ok on a Mori machine and 0 ok on a non-Mori one is measuring the machine.

### 5.7 When a negative control stops being a control

The `guest-run.sh` self-test above grew to 26 cases as the console-reuse and privilege paths were added,
and on re-run it reported **24 passed, 1 failed**, then **24 passed, 2 failed**. Both were harness faults,
not runner faults, and both came from the same mistake: the two negative controls took their "previous
revision" from `git show HEAD:scripts/vm/guest-run.sh`, a revision that already contained the fix under
test. The control was therefore comparing the runner with itself, so once the fixes were committed the
control could no longer fail, and a later block then read a work file the rewritten control step no longer
created (exit 127). A control that cannot fail is not a control, and a suite whose result depends on when
it happens to be run is a suite nobody can re-verify.

`control_revision <marker> <file>` now selects the newest revision that still *lacks* that marker, and a
control whose revision cannot be found is counted in a third summary column, `controls unavailable`,
rather than passing silently. Both original controls resolved to `d3c7217`, the commit that fixed the
`grep -q` pipefail fault and introduced the root-shell check — which is the right answer, because that is
the revision that trusted a user shell as root. Final run:

```
$ bash scripts/vm/test-guest-run.sh
== 26 passed, 0 failed, 0 controls unavailable
```

`/data/mori-p4/logs/test-guest-run-rerun3.log`, after `test-guest-run-rerun.log` (24 passed, 1 failed) and
`test-guest-run-rerun2.log` (24 passed, 2 failed). The two failing logs are kept: they are the evidence
that the controls bite, and that the failure was in the comparison rather than in the runner.

The other harness self-tests were re-run after the shellcheck quoting fixes recorded in
PHASE4-QUALITY-REPORT.md §3.1, because a style fix that altered a D-Bus signature would otherwise have been
discovered in the VM, where a run costs the better part of an hour:

| suite | result | log |
|---|---|---|
| `test-install-harness.sh ok` | pass — 21 option values arrived as strings, `Install` was called, the run stopped at "no partition labelled Mori" | `install-harness-selftest-ok-2.log` |
| `test-install-harness.sh incomplete` | pass — a service reporting incomplete options is blamed on the encoding, no install | `install-harness-selftest-incomplete-2.log` |
| `test-install-harness.sh nooffer` | pass — a disk the installer does not report stops the run before `Install` | `install-harness-selftest-nooffer-2.log` |
| `test-install-harness.sh oracle` | pass — records that the stub cannot tell the two dictionary spellings apart | `install-harness-selftest-oracle-3.log` |
| power harness | 12 passed, 0 failed | `power-harness-selftest-2.log` |
| serial drive | 7 passed, 0 failed | `serial-drive-selftest-2.log` |

All logs in `/data/mori-p4/logs/`.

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

## 7. Restart and shutdown: why a machine cannot report its own power off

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

When this section was written, neither journey had been observed on a real Mori boot, and the honest
record was twelve measured and two not. §11 closes that: both have now been observed on the **installed
system**, asked for through `org.cutefish.Session`, and judged from this host's own view of the QEMU
process and the console transcript.

## 8. What §3 to §7 had not yet proved

Four things in the sections above were still claims rather than measurements when they were written, and
each one is closed below. Recording them in this order matters, because the interesting part is not that
they were unproven — it is that **three of the four turned out to be wrong in a way the harness could not
have seen.**

| what was unproven | how it was closed | what it turned out to be |
| --- | --- | --- |
| that the installer accepts the option dictionary from a console caller (§4) | `scripts/vm/probe-install-call.sh`, against the daemon the image ships — §9.2 | it did not. The first install attempt died on `Incomplete options`, and the harness had previously called that spelling a success |
| that polkit lets this caller through at all (§4) | the same run: `Install` was accepted with `MORI_POLKIT_TEST_OVERRIDE` unset and `MORI_INSTALL_BLOCKED_POLKIT` never printed — §9.3 | yes, on the live image's root console session; the installed system is another matter, because nothing in the harness could ask it without a shell on it |
| that an installation completes (§4, §5) | the target disk read back from a second live boot, the installer's own log inside it, then the disk booted as its own system — §9.4, §9.5 | it did complete: `/var/log/installer/cutefish-installer.log` on the target was written at 19:48:04, eight seconds after the console's last line, and dpkg reports 978 `ii` entries and no others |
| that Gate D holds on an installed system rather than a live one (§3) | `mori-inst3` run, and the live medium re-measured with the same corrected journeys — §10 | 11 ok / 0 fail / 1 blocked on both, with a negative control that moves the number — §10.3 |

## 9. Installation on a disposable disk

### 9.1 The machine, and the one disk it was allowed to write

`mori-live3`: the image above (`mori-os-validation.iso`, build `20261226180943`, 1,667,891,200 bytes,
SHA-256 `95b7d091c1bfc3bb56c393c302ccdaf6eafafe65b00636e72b65470c50320d8c`) on the same q35/TCG machine as
§5, with one extra virtio disk — `/data/mori-p4/vm/mori-live-target.qcow2`, 25 GiB virtual, created by
`make-disk.sh`. That disk is the only thing any run in this section wrote to. No host partition, no loop
device, no removable media, and the owner's machine was never in scope; the other qcow2 on this host,
`rehearsal-disk.qcow2`, is still 196,992 bytes, which is what a disk that has never been installed onto
weighs.

### 9.2 The encoding, measured against the daemon that ships

Run `20261226T193323Z-16895` — `scripts/vm/probe-install-call.sh`, host log
`/data/mori-p4/logs/vm-probe-install-call-1.log`, output
`/data/mori-p4/vm/mori-live3-20261226T193323Z-16895.out`. Every spelling carried the same
`disk = /dev/mori-not-a-disk`, so `checkOptions()` had to refuse it and the refusal itself is the proof
the value arrived. `GetDisks` was read first: `aa{sv} 1 4 "model" s "0x1af4" "path" s "/dev/vda"
"removable" b false "size" t 25769803776`, and the installer offered `/dev/vda`.

| spelling sent by the client | the shipped daemon's answer |
| --- | --- |
| `busctl … a{sv} N key v s value` | `Call failed: Incomplete options` — and the harness's own note that **the service read no options from this call** |
| `busctl … a{sv} N s key v s value` | `Failed to create bus message: Invalid argument` — never left the client |
| `busctl … a{sv} N key s value` | `Call failed: Not a disk the system can be installed on: /dev/mori-not-a-disk` |
| `gdbus` with a real `a{sv}` GVariant | the same `Not a disk the system can be installed on: /dev/mori-not-a-disk` |

Only the last two rows are a dictionary Qt can read. `busctl` already boxes each element in the variant
that `{sv}` asks for; writing `v` again produces a variant inside a variant, which `QDBusMessage::read(QVariantMap)`
takes nothing from. `install-in-guest.sh` had been sending the second row's cousin, which is why the first
install attempt (§9.3) failed the way it did.

**The product half of this is a defect, not a harness problem.**
`daemon/installerservice.cpp:137` is `call.read(map);` with the return value discarded, and the next line
rejects the empty map as `Incomplete options`. A message whose body could not be deserialised and a
message that genuinely carried no options are therefore reported to the user identically — the same error
that a mis-typed form would produce. The GUI cannot hit it (it sends a real `QVariantMap`), so it is
invisible from the product's own tests; anything else that talks to this interface finds it immediately
and gets no hint that the problem is on the wire. Recorded as a known issue; not patched in this phase.

And **the harness half**: the stand-in service in `scripts/vm/fake-installer-service.py` accepts both
spellings, because dbus-python flattens a doubly-boxed variant before the handler sees it. That is now a
measured fact rather than an argument — `oracle` mode of `scripts/vm/test-install-harness.sh`
(`/data/mori-p4/logs/install-harness-oracle-2.log`, 3 passed / 0 failed) sends both forms to the stub and
reports that all 12 values of each arrive as strings either way. The stand-in cannot discriminate the
encoding, so no passing run of the other three modes ever could.

### 9.3 The install run

Attempt 1, run `20261226T193109Z-16725`, host log `logs/vm-install-1.log`, output
`vm/mori-live3-20261226T193109Z-16725.out`: preflight passed (medium `/run/live/medium`, squashfs
1,479,647,232 bytes, service file present, unit `static, inactive`, binary `/usr/bin/cutefish-installer`,
polkit action file present, `/dev/vda` 25 GB against the installer's 16 GB floor), the installer offered
`/dev/vda`, and the bad-disk probe answered `Incomplete options`. The script said
`MORI_INSTALL_FAILED the options did not arrive as a dictionary of strings - the encoding is wrong, not
the installer` and exited 1. Nothing was written to the disk.

Attempt 2, run `20261226T193632Z-17017`, host log `logs/vm-install-2.log`, output
`vm/mori-live3-20261226T193632Z-17017.out`, with §9.2's spelling:

```
19:36:37 probe bad disk: Call failed: Not a disk the system can be installed on: /dev/mori-not-a-disk
19:36:37 probe 1 ok, the disk string arrived intact
19:36:37 probe system username: Call failed: Not a user name that can be used: root
19:36:37 probe 2 ok, checkOptions accepted the disk and refused the account
19:36:37 installer log already holds 0 line(s)
19:36:38 Install:
```

`Install` returned no error, which is the polkit answer: the action file ships
`allow_active` and this caller was the active local root session on the console, and
`MORI_POLKIT_TEST_OVERRIDE` was left unset, so **no temporary polkit rule was written and none of the
artifacts need the caveat that option carries.** The two probes are what makes that meaningful — they run
before the authorisation check in `InstallerService::install`, so a refusal there says nothing about
polkit, while an accepted `Install` says the caller was authorised.

After that the installer's own progress text streamed onto the console for eleven minutes: `lsblk`, the
`unsquashfs` percentages, `chroot /run/cutefish-installer/target chpasswd` at 19:40:09,
`Removing live-config-systemd (11.0.5)` at 19:40:25, `Purging configuration files for
live-boot-initramfs-tools` at 19:40:40, `Get:2 file:/run/live/medium … grub-efi-amd64 2.12-9+deb13u4`,
`Creating config file /etc/default/grub with new version` at 19:41:11, `Found linux image:
/boot/vmlinuz-6.12.122+deb13-amd64`, and then `update-initramfs: Generating
/boot/initrd.img-6.12.122+deb13-amd64` repeatedly until the transcript's last line, 19:47:56.

The run never printed a marker, and the host log ends `!! no exit marker within 2400s; the run is still
going, or the console died`. What §9.4's evidence now shows is that the install finished **inside the
window in which the harness lost the console**: the installer's own log on the target was written at
19:48:04, the last line the guest ever typed into its output file is timestamped 19:47:56, and the poll
loop runs every 15 seconds. The console went silent between the last progress read and the next one, which
is also where the machine's own account of its power handling becomes relevant — a later live boot measured
`power-key/lock handling: s "suspend"` from the session service, and this image's live session does have a
sleep path — but the cause of that specific silence cannot be pinned down from a guest that stopped
talking, so it is recorded as unproven, with the sleep targets masked on every subsequent long run as the
only defence that costs nothing (§12.6). What is *not* in doubt is the outcome, and the reason it is not in
doubt is the next section.

### 9.4 The proof, taken from the target disk

`scripts/vm/inspect-installed.sh`, run from a second live boot (`mori-live4`), output
`vm/mori-live4-20261226T201535Z-29031.out` and `…T201920Z-29759.out`, host logs
`logs/vm-inspect-installed-{1,2}.log`:

| what | measured on the installed disk |
| --- | --- |
| partitions | `/dev/vda1` vfat ESP `UUID=7494-DB40`; `/dev/vda2` ext4 `LABEL=Mori` `UUID=7d5fc60c-126c-4fe8-9ba0-4374d9a059e9`, 23.5G |
| identity | **not established by this table row** — see the paragraph below. `/etc/os-release` → `ID=mori`, `NAME="Mori OS"`, `VERSION_ID="1.1"`, `PRETTY_NAME="Mori OS 1.1 (trixie)"` is established instead by the journey run *inside* the installed system (§10.2), and by the medium itself (`scripts/iso/read-from-iso.sh`: `/etc/os-release -> /usr/lib/os-release`, and that file is `ID=mori`). |
| account | `mori uid=1000 shell=/bin/bash`; hostname `mori-vm` |
| fstab | both UUIDs, `/` ext4 `defaults,noatime 0 1`, `/boot/efi` vfat `umask=0077,nofail` |
| package database | 978 packages; dpkg log's last records `19:41:18 status installed shim-signed …` |
| kernel | `6.12.122+deb13-amd64`, `vmlinuz` 12,199,872 bytes, `initrd.img-…` 140,532,438 bytes **dated 19:48**, i.e. written after the transcript stopped |
| bootloader | `/boot/grub/grub.cfg` dated 19:41, `unicode.pf2`, `locale`, `fonts` — `grub-install` ran to the point of writing its config |
| session | `mori-wayland.desktop` and `cutefish-wayland.desktop` in `/usr/share/wayland-sessions`; `display-manager.service` enabled |
| the old name | `cutefish-installer` **ABSENT** from the installed system — `InstallJob::removeLivePackages()` (`installjob.cpp:456`) ran, and it is the last step before the bootloader stage |

So the question "did the installer finish" is answered by the disk, not by the console: every step up to
and including `update-initramfs` left its mark, the live-only packages were purged, and the file the
interrupted step was generating exists with a timestamp after the transcript's last line.

**The identity row of that table was withdrawn and re-derived** (§12 item 11). `inspect-installed.sh` grepped
`/mnt/installed/etc/os-release` while running *inside the live system*, and Debian's `/etc/os-release` is a
symlink to the absolute `/usr/lib/os-release` — so the grep read the live system's file, which says Mori, and
the row looked like confirmation of something it had not measured. Two independent readings do establish it:
the boot journey run on the installed disk booted **on its own** (§10.2, `os-release: id=mori name=Mori OS
/usr/lib: id=mori`, and that same journey reported `id=debian` on the superseded image, which is the control
showing it can fail), and the medium itself, read with a link-safe reader (§12 item 11). The script now resolves
mount-relative and prints which file it actually opened.

**The installer's own record, read off the installed system.** `inspect-installed.sh` looked for
`/var/log/cutefish-installer.log` and reported it absent, which was a bug in the harness: the job copies
its log to a different path — `copyLog()` writes
`<target>/var/log/installer/cutefish-installer.log` (`installjob.cpp:567-575`), and `copyLog()` is the
second-to-last statement in the whole job (`installjob.cpp:138-141`, after
`chroot update-initramfs -u -k all`, before the final `sync`). Reading that path needed the installed
system itself, so the disk was booted a fourth time (`mori-inst4`,
`/data/mori-p4/vm/mori-inst4-20261226T223744Z-70091.out`, host log
`logs/vm-installed-evidence-1.log`, guest exit `MORI_EXIT_0`):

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

The file exists, is mode 0600, and is stamped 19:48:04 — so the job reached `copyLog()`, which is past the
bootloader stage, past `update-initramfs`, and one statement before the `sync` that ends it. The same boot
counted the package database from the inside: **978 `ii` entries, and the list of entries whose status is
not `ii` is empty** — no half-configured or unpacked package left on the installed system. That is an
installation reported complete by the installer's own log, on the system that log describes, and it is
stronger than the marker line this harness was built to look for.

### 9.4b The identity of what got installed

From the same run: `dpkg-query` counts **17 packages named `cutefish-*` and 6 named `mori-*`** on the
installed system (the 23 Mori-family packages, plus `xdg-desktop-portal-cutefish`); `cutefish-installer`
has no dpkg entry at all, purged by the step the apt history records —
`apt-get --yes --autoremove purge cutefish-installer live-boot live-boot-initramfs-tools live-config
live-config-systemd live-tools`, Start 19:40:22, End 19:40:40. Only `mori-desktop` and `mori-release` carry
this image's build stamp (`1.1+git20261226180937.b82ea39+ci20261226180943`); the rest came from the earlier
CI run `+ci20261226140957`, which is the honest reason §13 lists the rename as unfinished. `/etc/mori-release`
is absent on the installed system, and the getty banner reads `Debian GNU/Linux 13 mori-vm`.

### 9.5 The installed disk, booted on its own

Two failures came first, and both were the harness's:

- `-boot order=c` with a freshly copied `OVMF_VARS.fd` booted the **DVD**, not the disk. The installed
  system's `Boot0008` exists only in the variables file the install boot wrote, so `boot-iso.sh` gained
  `VARS_FROM` and says so out loud (mori-os `529432c`).
- The first successful disk boot produced firmware lines and then nothing
  (`vm/mori-inst-serial.log`, 390 bytes): **the installer's own `grub.cfg` carries no `console=` on any of
  its three kernel command lines**, because it comes from Debian's stock `/etc/default/grub`, and the image
  ships no `openssh-server` (host-forwarded 2222 reaches nothing). A system that boots perfectly well and
  says nothing to the only port this host has is indistinguishable, from here, from a system that does not
  boot. `inspect-installed.sh` now appends `console=ttyS0` to the generated `grub.cfg` on the disposable
  disk — `/etc/default/grub` is left as the installer wrote it, and the run keeps
  `grub.cfg.mori-harness-backup` plus `/etc/mori-validation-harness.note` recording the edit.

After that, `mori-inst2` and `mori-inst3` booted the installed system and
`vm/mori-inst2-serial.log` / `mori-inst3-serial.log` record it: `Mori: clean, 59785/1540096 files,
1080278/6159872 blocks` from the filesystem check, systemd to `multi-user.target`, `mori@mori-vm:` on the
console. The firmware line is the identity finding, though:

```
BdsDxe: starting Boot0008 "debian" from HD(1,GPT,85BB8F25-…,0x800,0x100000)/\EFI\debian\shimx64.efi
```

That is not Debian's default and not a packaging accident: **the installer asks for it**, with
`{"grub-install", "--target=" + plan::efiTarget(), "--efi-directory=/boot/efi", "--bootloader-id=debian",
"--recheck", …}` at `mori-installer/daemon/installjob.cpp:499`, `--force-extra-removable` two lines below
it — which is why the ESP holds `\EFI\debian\{shimx64,grubx64,mmx64}.efi` alongside
`\EFI\BOOT\BOOTX64.EFI` (measured in §9.4b), and why the firmware entry is named `debian`. Renaming
Mori's packages changes none of that; the string is in the product. Recorded as a known issue with its line
number rather than patched here, because changing a bootloader id changes what an existing installation
boots from, and that deserves its own validation run rather than a drive-by edit.

### 9.7 The same disk, booted with nothing in the drive — and then with no drive at all

Everything in §9 reached the installed system on a VM that still had the ISO attached: `boot-iso.sh` passed
`-cdrom` unconditionally, for live boots and disk boots alike. A person who installs this system takes the
USB stick out, so the claim "it boots from its own disk" had been made on a machine nobody ends up with.

`boot-iso.sh` grew `NO_CDROM=1`, and then `NO_DEFAULTS=1`, and `scripts/vm/no-medium-boot-evidence.sh` was
written to be run inside the guest by `guest-run.sh` — reporting the block-device table, the kernel command
line, the root filesystem, systemd state, the package counts, the installer's log, and a `VERDICT` line
that is phrased so it can be wrong. Three runs, on qcow2 overlays of `mori-live-target.qcow2` so the
installed disk itself was never mutated by a test:

| run | host configuration | what the firmware did | what the guest saw | outcome |
|---|---|---|---|---|
| `mori-nocd` | `NO_CDROM=1`, installer's NVRAM | `BdsDxe: starting Boot0008 "debian"` | **`sr0 rom 2048 QEMU DVD-ROM`**, `/proc/sys/dev/cdrom` present with 6 entries, 5 optical lines in dmesg | booted; `VERDICT: an optical device IS present (1 rom, 1 sr) - this run did not test the empty-drive case` |
| `mori-nodev` | `NO_CDROM=1 NO_DEFAULTS=1`, installer's NVRAM | `BdsDxe: starting Boot0008 "debian"` | 0 rom, 0 sr, `/proc/sys/dev/cdrom` absent, 0 optical dmesg lines | **booted**, `VERDICT: no optical device exists in this machine` |
| `mori-freshnv` | as `mori-nodev` but a **factory `OVMF_VARS.fd`** — no `Boot0008`, nothing that has ever seen this installation | `BdsDxe: starting Boot0001 "UEFI Misc Device" from PciRoot(0x0)/Pci(0x4,0x0)` | none | **booted** |

The middle row is the finding, and it is a finding about the harness: **dropping `-cdrom` does not remove
the drive.** QEMU builds an empty IDE CD-ROM into a q35 machine by default, so the obvious way to test this
configuration tests an empty tray instead of a missing device, and a report written from that run would
have said "boots with no optical device" while the guest was still enumerating one. `-nodefaults` is what
removes it, which is safe here only because every device this harness needs — disk, NIC, serial, monitor,
9p share, pflash, GPU — is named explicitly.

Run 3 is the one that says something about the product rather than the harness: a machine whose firmware
has no memory of the install still comes up, through the fallback name that `--force-extra-removable`
writes. The mechanism is inferred, not observed — the serial log names the device path, not the file — and
`/boot/efi/EFI/BOOT/grub.cfg` is absent on the disk, which is consistent with the chain documented in
§9.4b.

What the three runs measured about the system, identically each time (`mori-nodev-20261227T003315Z-105291.out`,
`mori-freshnv-20261227T003853Z-105620.out`):

```
root: /dev/vda2 ext4 23G rw,noatime    LABEL="Mori"   UUID=7d5fc60c-126c-4fe8-9ba0-4374d9a059e9
system state: running                  failed units: 0
cutefish-dm.service: active / enabled
dpkg installed: 978                    packages not in state "installed": 0
cutefish-installer: no dpkg entry
count cutefish-*: 17                   count mori-*: 6
/etc/os-release -> /usr/lib/os-release (ID=mori); /etc/os-release.debian: ID=debian BUILD_ID=20261226T181213Z
systemd-analyze: 21.291s kernel + 37.530s userspace = 58.821s      # TCG; not a hardware boot time
```

### 9.8 What the harness had already changed on that disk

Because all three boots above used a disk that earlier runs had modified, `scripts/vm/harness-footprint.sh`
was run inside the guest to ask it (`mori-nodev-20261227T004339Z-105947.out`):

- `/etc/mori-validation-harness.note`, 662 B, mode 644, mtime 20:49:45, three entries: `console=ttyS0`
  appended to `/boot/grub/grub.cfg`, sleep targets masked, `[Autologin]` in `/etc/cutefish-dm.conf`.
- `/boot/grub/grub.cfg`: 3 lines carrying `console=ttyS0`, mtime 20:19:32 — **the harness's**, mode 600.
- `/etc/default/grub`: mode 644, mtime 19:41:07, i.e. written during the install, **0** lines containing
  `console=`; `/boot/efi/EFI/debian/grub.cfg` 117 B likewise 0. So the product's installed system puts no
  console on the kernel command line, and on a machine whose only output is a serial port it boots
  silently — which is why this whole area is reachable at all, and why it is a known issue (KI-16) rather
  than a detail of the test rig.
- `/etc/cutefish-dm.conf` was written by `enable-autologin.sh` in full, with its own header saying the
  product default is a greeter that asks for a password; there is no backup file, because the product had
  none. `/etc/sddm.conf.d` is absent: the earlier attempt's file was removed as inert (§12).
- `serial-getty@ttyS0.service`: `enabled-runtime / active`, started because the kernel says ttyS0 is a
  console — i.e. because of the harness's edit, not the product's.
- `/etc/issue` = `Debian GNU/Linux 13 \n \l`, `/etc/issue.net` = `Debian GNU/Linux 13` — the product's
  own files, as installed.

The consequence for §10 and §11 has to be stated plainly rather than buried: **the fourteen journeys ran on
a system whose session starts without a password**, because this validation host has no display to type at.
That proves the compositor, display manager and session come up and stay up; it does not prove the greeter
authenticates anyone. And the boots in §9.7 prove the disk boots with the drive gone, not that a person
with only this image and a keyboard would have seen a prompt on a screen.

## 10. Gate D, measured on the installed system

### 10.1 The first installed run: 5 ok, 4 fail, 3 blocked — and all four failures were one cause

`vm/mori-inst2-20261226T204054Z-34086.out`, host log `logs/vm-journeys-installed-4.log`. The transcript
says what went wrong before any journey did: `compositor pid: 740 wayland display: none`, `login` ok but
`compositor running as the logged-in user: 740 (cutefish-greeter)`. The journeys had been run against the
**greeter's** session, so `org.cutefish.Services`, `org.cutefish.Launchpad` and `org.cutefish.Session`
had no owner and `launch-app`, `desktop-settings`, `package-install` and `logout` failed on
`The name … was not provided by any .service files`, with `launcher`, `window-management` and `workspaces`
blocked behind them.

The cause was in this harness, not in the image: `enable-autologin.sh` had been writing
`/etc/sddm.conf.d/90-mori-validation-autologin.conf`, and `mori-display-manager` is a fork of sddm that
does **not** read sddm's configuration layout — `daemon/config.cpp:13-45` loads `Autologin/User`,
`Autologin/Session` and `Autologin/Relogin` from the single file `/etc/cutefish-dm.conf`, and
`daemon/daemon.cpp:186-205` passes that id straight to `findSession()`, so the value is `mori-wayland`
without the `.desktop` suffix. The rewritten script writes that file, removes the inert one from the disk,
and masks the sleep targets (`vm/mori-inst2-20261226T204923Z-35472.out`, `MORI_AUTOLOGIN_DONE`,
`display manager unit: active, enabled`).

### 10.2 The installed system: 11 ok, 0 fail, 1 blocked

`vm/mori-inst3-20261226T210228Z-36631.out` (74 lines), host log `logs/vm-journeys-installed-7.log`, guest
exit `MORI_EXIT_0`:

```
GATE_D_SUMMARY ok=11 fail=0 blocked=1 total=12
GATE_D_POWER not-measured-here see scripts/vm/power-journeys.sh
```

The evidence lines worth quoting are the ones that cannot be satisfied by a package being installed:

- `boot`: `os-release ID: mori`, `reached multi-user.target: running`, `failed units: 0`,
  `boot: qemu, no live medium` — the last one is what distinguishes it from every run in §5.
- `login`: `compositor running as the logged-in user: 781 (mori)`, `display manager: active (enabled)`.
- `window-management`, measured on bounds (mori-os `c9b6ef9`):
  `62,34,900,640 -> moved to 182,114,900,640 -> resized to 82,54,840,580 -> snapped to 0,32,512,644, state
  reported by the compositor: primary-snapped`, plus `minimise returned true, state after: minimized;
  restore returned true`.
- `package-install`: `check returned rc=0`, `state before: s "up-to-date", state after: s "up-to-date"`,
  the apt backend module present, and `pkcon: absent` recorded as a fact about the image.
- `logout`: `compositor was 781, is now 3078`, `sessions now: 5` — the greeter brought a new session up.
- `workspaces`: **blocked, not passed.** `names mentioning workspace/desktop/virtual: 0` from the
  compositor's own introspection of `org.cutefish.Dock` and `org.cutefish.WindowDebug1`. The product does
  not implement a virtual-desktop interface on this image; the journey is a known issue (§13), not a tick.

### 10.3 The live medium, re-measured with the same journeys, and the control

The corrected journeys were then run against the live system as well, so that "the installed system is
better" is a comparison rather than an assumption. `vm/mori-live5-20261226T214423Z-47287.out`
(host log `logs/vm-journeys-live-2.log`): **ok=11 fail=0 blocked=1 total=12** — the same shape as §10.2,
with the same single blocked journey.

The negative control, because a check that cannot fail is not a check. The same image, the same script,
one host-side variable — `GUEST_ENV="JOURNEY_WM_APP=cutefish-calculator"` — which points the window
journey at a fixed-size dialog. `vm/mori-live5-20261226T215638Z-57256.out`
(`logs/vm-journeys-live-negative.log`):

```
JOURNEY window-management      blocked
    | the window under test (cutefish-calculator, id 6) cannot be resized by the compositor: asked
    | 220x443, kept 280x503, so canSnap() is false by design and a snap cannot be measured on it
GATE_D_SUMMARY ok=10 fail=0 blocked=2 total=12
```

The number moved, and it moved to a `blocked` with a reason naming the app, the geometry and the
compositor function — `wm::WindowState::canSnap()` is false for a window the compositor will not resize,
which is correct behaviour for a calculator, not a failure. Nothing about the guest changed between the two
runs. `GUEST_ENV` exists because the first attempt at this control proved a different defect: a host
environment variable does not reach a guest at all (§12.2).

## 11. Restart and shutdown, observed

Both journeys were run against the **installed** system, booted from its own disk, asked for through the
product's session interface (`reboot` / `powerOff` on `org.cutefish.Session /Session`), and judged only
from what this host can see. The console reached them as an ordinary user: `guest-run.sh` logged in as
`mori`, then `sudo -i` with the installed password from `/etc/mori-installed-pass`, and read the uid back
before believing it — `logs/vm-power-restart-installed-3.log` shows the `MORI_ROOT_0` check.

```
vm/mori-power-20261226T212256Z-40600.out      POWER_REQUEST reboot   POWER_REPLY rc=0 (void method, no answer)
   -> JOURNEY restart                ok
      | console bytes after the request: 11068
      | new firmware banners after the request: 2   new login prompts: 2
      | qemu pid 40489 still running: yes   window used: 15s of 600s
      | machine started with -no-reboot: no
      | the same QEMU process came back through the firmware: a restart, not a new boot
vm/mori-power2-20261226T212559Z-41462.out     POWER_REQUEST powerOff POWER_REPLY rc=0
   -> JOURNEY shutdown               ok
      | console bytes after the request: 10144
      | qemu pid 41033 still running after 10s: no
      | exit code the boot driver recorded: 0
      | new firmware banners after the request: 0 (a reboot is not a shutdown)
```

Two earlier runs are kept because they are the ones that found the bugs:
`logs/vm-power-restart-installed-1.log` failed with `no console transcript`, which was the harness
demanding a fresh-boot marker from an attached run, and `logs/vm-power-shutdown-installed-2.log` reported
`shutdown fail` because an ATTACH-mode driver cannot have recorded an exit code — the correct verdict then,
and the reason `power-journeys.sh` now compares the boot's timeout window against the transcript's first
connection in that mode instead. Neither verdict was "fixed" by relaxing the check: the check that passes
above is the same check, on a run where the driver could record the exit.

**Gate D therefore stands at fourteen journeys: thirteen measured ok and one blocked.** The live and
installed measurements are §10.2, §10.3 and this section; nothing here is a host-side observation of a
guest's self-report.

## 12. Defects found while doing §9 to §11

Each of these was found by a run, not by reading, and each is now either a committed harness change or an
open item. `scripts/vm/test-guest-run.sh` (26 checks), `test-serial-drive.sh` (7), `test-power-harness.sh`
(12) and `test-install-harness.sh` (6 + 3 + 3 + 3 in four modes) were all re-run after the changes and are
0-failed: `/data/mori-p4/logs/guestrun-selftest-13.log`, `serial-drive-selftest-2.log`,
`power-harness-selftest-2.log`, `install-harness-selftest-2.log`,
`install-harness-selftest-incomplete-2.log`, `install-harness-selftest-nooffer-2.log`,
`install-harness-oracle-2.log`.

1. **"It reached the bus" is not an encoding proof.** §9.2. A client that can send a D-Bus call is not a
   client whose call can be read; only the service's own answer discriminates, and a python stand-in
   cannot be the judge because dbus-python flattens the double boxing.
2. **A host environment variable does not reach a guest.** The first negative control ran with
   `JOURNEY_WM_APP` set on the host and the guest never saw it, so the control appeared to pass for the
   wrong reason. `guest-run.sh` now carries `GUEST_ENV` through the 9p share and prints what it carried
   (mori-os `95c06af`).
3. **"The console already holds a shell" must not imply root.** On the installed system the console is an
   ordinary user's getty; the harness skipped its login because a shell was there. It now reads `id -u`
   back from the guest and escalates before believing (§11's log line).
4. **Fixed wait windows are systematically too short under TCG.** `serial-drive.py` typed the next line
   while the guest was still parsing the last one; it now waits for the prompt it is replacing
   (mori-os `0c2c0cb`), and `busctl` calls get `--timeout=${BUS_TIMEOUT:-300}` because the installer
   answers from inside an asynchronous polkit check while busctl's own default is 25 s.
5. **`-boot order=` does not make OVMF boot a disk** (§9.5): the boot entry lives in the variables file.
6. **A long run must not be at the mercy of the guest's power policy.** The install's console went silent
   in the same few seconds in which the installer wrote its final log line (§9.3), and the only sleep
   setting this host could measure on that image was `handle-suspend-key = suspend`; the cause of that
   silence was never pinned down, because the machine that would have had to say so stopped talking. Every
   long run now masks `sleep.target suspend.target hibernate.target hybrid-sleep.target` in the guest
   before it starts, which is a live-session setting in a disposable VM and not a change to any image — and
   it is why §9.4's proof had to come off the target disk rather than off the console.
7. **An sddm fork does not read sddm's configuration.** §10.1 — the inert file is gone, and
   `enable-autologin.sh` writes `/etc/cutefish-dm.conf`.
8. **An installed Mori system is silent on this host's only console** (§9.5): no `console=` in the
   installer's `grub.cfg`, no sshd. Left as a product question rather than papered over in the image:
   `inspect-installed.sh` records its edit in a marker file inside the guest.
9. Two quoting bugs in the new `oracle` mode itself: an apostrophe inside a single-quoted `bash -c` block,
   and nested single quotes inside `tr '\n\r' '  '`. Both broke the script at run time rather than at
   parse time; fixed in mori-os `2eac98e` by writing per-spelling output files instead.
10. **The harness looked for the installer's log at a path the product does not use.**
    `inspect-installed.sh` checked `/var/log/cutefish-installer.log` and printed `absent line(s)`, which read
    as "the installer left no record on the target". It does: `copyLog()` puts it in
    `/var/log/installer/`, and §9.4b found it there, 385 lines, stamped 19:48:04. A wrong path in a check is
    the worst kind of harness bug, because it produces a plausible negative. Both paths are read now.

11. **Reading a mounted tree's absolute symlink reads the running system instead.** Found while writing
    this section's final draft, not during a run, and it invalidated one row of §9.4. Debian's
    `/etc/os-release` is a symlink to the absolute path `/usr/lib/os-release`; `inspect-installed.sh:56`
    grepped `/mnt/installed/etc/os-release` from inside the *live* system, so the link resolved to the live
    system's own `/usr/lib/os-release` — which says Mori — and the result was reported as the installed
    disk's identity. A check that reads the wrong system and gets the answer it wanted is worse than a check
    that fails, because it is never questioned. The same class of bug was then found in
    `scripts/iso/read-from-iso.sh`: `cat "$root$p"` on the extracted squashfs followed the same absolute link
    to the **build host**, and this host runs Ubuntu 22.04, so the tool printed
    `PRETTY_NAME="Ubuntu 22.04.5 LTS"` as a measurement of a Mori image, exit status 0.

    Both readers now resolve links hop by hop *inside* the tree they were given, and refuse a target
    containing `..`, a chain longer than six, or a target that is not in the tree. Seven controls for
    `mnt_read` (`/data/mori-p4/logs/mnt-read-controls.log`): absolute link inside the tree resolves and prints
    `ID=mori`; regular file prints without a hop line; missing path returns 1; **a link pointing at a file
    outside the tree returns 1 and leaks nothing** — the log was grepped for the word `ubuntu` and found 0
    occurrences; a relative link containing `..` is refused rather than guessed; a plain relative link
    resolves; a two-link cycle stops at six hops. The reader against the delivered image now reports
    `/etc/os-release -> /usr/lib/os-release` with `ID=mori`, `NAME="Mori OS"`, `VERSION_ID="1.1"`, and
    `/etc/os-release.debian` (`ID=debian`, `BUILD_ID=20261226T181213Z`) as the file `mori-release` moved
    aside — `/data/mori-p4/logs/image2-etc-os-release-fixed.log`. The same tool on the superseded image
    reports `/etc/os-release` as a **regular file** saying `ID=debian`, `BUILD_ID=20261226T155443Z`
    (`/data/mori-p4/logs/image1-os-release-read.log`), which is the defect the rebuild fixed, read off the
    medium rather than inferred.

    `check-iso.sh` is where this belongs, and it did not have it: 39 checks passed on an image whose
    `/etc/os-release` answered Debian, because every one of them inspected `/usr/lib/os-release`, which was
    already correct. An assertion was added for the file a booted system actually opens, resolving the link
    inside the extracted tree. Its negative control is the first image itself, which the check now has to
    reject.

## 13. What is still open, and what this does not license anyone to say

Established, with artifacts: the image builds, boots, and identifies itself as Mori (§5, §6); it installs
onto a disposable disk and that disk boots as its own system (§9); thirteen of Gate D's fourteen journeys
pass on the installed system and restart and shutdown are observed (§10, §11); the failures found on the
way were fixed in the harness or recorded as product defects, and each fix has a negative control or a
self-test that shows it can fail.

Not established, and not to be claimed:

1. **Nothing here ran on real hardware, GPU, or a non-TCG CPU.** Every wall-clock figure in this document
   is an emulator figure — §1.
2. **`workspaces` is not implemented by the product** and is reported as blocked, not passed, in every run.
3. **No ISO has been published and no repository endpoint exists.** The image is a development and
   validation artifact, named `mori-os-validation.iso` for that reason.
4. The installer's `Incomplete options` conflation (§9.2), the live-session idle suspend during install
   (§9.3, §12.6), the missing `console=`/sshd on an installed system (§9.5, §12.8), and the
   `Boot0008 "debian"` / `\EFI\debian\shimx64.efi` path (§9.5) are owner decisions, not things this phase
   should change unasked.
5. **`mori-os#19` is not merged.** Phase 4 acceptance is the owner's call, and the criteria left to make
   it are in `PHASE4-FINAL-REPORT.md`.
6. Two known issues found outside the VM runs — a red layout test on `mori-clock` `main`, and the
   `mori-packaging#6` README that is not a duplicate — are recorded in `PR-TRIAGE.md` and the known-issues
   artifact rather than being fixed blind from a host that cannot build Qt 6.8 packages.
