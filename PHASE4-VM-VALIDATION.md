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

## 5. Results

Nothing yet. At the time of writing the package archive is still building, no Mori ISO exists, and
no VM has booted a Mori image. This section will contain, for each run: the image name and SHA-256,
the QEMU command line, the wall-clock durations labelled as TCG durations, the boot transcript, the
journey table with pass/fail and the output that decided it, and the defects found with the commit
that fixes each.

Until it does, Phase 4 is **not** VM-validated, and no artifact from this host should be described
as such.
