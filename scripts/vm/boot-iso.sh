#!/usr/bin/env bash
# Boots a Mori OS image under QEMU and records what the machine actually did.
#
# This host has no /dev/kvm and no vmx/svm flag in /proc/cpuinfo: it is itself a guest
# with no nested virtualisation, so every run below is TCG - a software CPU emulation. That
# is worth stating on every artifact it produces, because a boot that takes eleven minutes
# under TCG says nothing about how the same image behaves on real hardware, and a validation
# report that quietly used the wall-clock time as a quality signal would be measuring the
# emulator. It also means a test that passes here has exercised the image, the bootloader,
# the kernel, the initramfs, systemd, the display manager and the compositor for real, and
# nothing about GPU drivers or acceleration.
#
# Display: -display none plus a serial console on a file. The compositor can run on the
# headless backend, and a screenshot of a text-mode boot is not evidence of a desktop. When
# a graphical session is what is being checked, USE_GL=1 switches to an egl-headless
# virtio-gpu, which is what makes a Wayland session possible with nobody at the machine.
#
#   SERIAL=socket  LOGDIR=... NAME=... UEFI=1 MEMORY=3072 NO_CDROM=1 boot-iso.sh IMAGE DISK [SECONDS]
#
# BOOT_ORDER selects what the machine boots from: d for a live image, c for a disk the live image
# installed itself onto. The same script does both, because the validation is one story - boot the
# delivered image, install from it, boot what the installer wrote - and two scripts would be two
# places for that story to drift apart.
#
# NO_REBOOT=0 lets a guest reboot re-boot the machine in place instead of ending the run. The
# default keeps -no-reboot, so a kernel panic that would loop forever on a real machine stops here.
# A restart journey needs the opposite: the evidence is the same QEMU process coming back with a
# login prompt, which -no-reboot deliberately forbids.
#
# Two serial modes, because two different things are being measured. The default -serial
# file: records the boot and nothing else: a validation run that only watches bytes arrive
# cannot log in. QEMU permits one chardev per serial port and the monitor's sendkey types
# into the PS/2 keyboard (tty1), not into the getty on ttyS0, so an interactive run puts the
# serial on a unix socket and hands it to serial-drive.py, which logs every byte and forwards
# lines written to <name>-serial.in. That input pipe is the only way in while the machine is
# running; a shell attached to the socket itself would take over from the logger.
set -Eeuo pipefail

image=${1:?usage: boot-iso.sh IMAGE DISK [SECONDS]}
disk=${2:?usage: boot-iso.sh IMAGE DISK [SECONDS]}
seconds=${3:-900}
name=${NAME:-mori-boot}
out=${LOGDIR:-/data/mori-p4/vm}
serial_mode=${SERIAL:-file}
mkdir -p "$out"
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

case "$serial_mode" in
  file) serial=(-serial "file:$out/$name-serial.log") ;;
  socket)
    serial_sock=$out/$name-serial.sock
    serial_in=$out/$name-serial.in
    rm -f "$serial_sock" "$serial_in"
    mkfifo "$serial_in"
    serial=(-serial "unix:$serial_sock,server,nowait")
    ;;
  *) echo "SERIAL must be file or socket, got: $serial_mode" >&2; exit 2 ;;
esac

# NO_CDROM=1 boots the disk with no optical device attached at all. Without it this script has
# always passed -cdrom, which means every "it boots from disk" claim in this phase was made on a
# machine that still had the image in the drive - a configuration no installed computer is in.
# The image argument stays required, because the alternative is a script that silently boots
# nothing when a path is mistyped; NO_CDROM is the caller saying on purpose what is being tested.
media=()
if [[ "${NO_CDROM:-0}" != 1 ]]; then
  media=(-cdrom "$image")
fi

# TCG, because there is no /dev/kvm to ask for KVM. -cpu max gives the emulated CPU the
# widest feature set QEMU can offer, which is closest to a modern x86 machine; -smp 4 and
# -m 3072 match what a real install of this desktop needs, not what is comfortable here.
args=(
  -name "$name"
  -machine "q35,accel=tcg"
  -cpu max
  -smp 4
  -m "${MEMORY:-3072}"
  -drive "if=virtio,file=$disk"
  "${media[@]}"
  -boot "order=${BOOT_ORDER:-d}"
  # Quoted rather than bare: a comma inside an unquoted array element reads to shellcheck (and to a
  # reader) as if it separated elements. The words are identical either way, which is the point of
  # quoting them - see the before/after element dump in PHASE4-QUALITY-REPORT.md.
  -device "virtio-net-pci,netdev=n0" -netdev "user,id=n0,hostfwd=tcp::${SSH_PORT:-2222}-:22"
  "${serial[@]}"
  -monitor "unix:$out/$name-qemu.sock,server,nowait"
  -virtfs "local,path=$out,mount_tag=morishare,security_model=none"
)
if [[ "${NO_REBOOT:-1}" == 1 ]]; then args+=(-no-reboot); fi

# OVMF for the UEFI path; the BIOS path is the same image with SeaBIOS, and which one the
# image supports is one of the things being measured rather than assumed.
if [[ "${UEFI:-0}" == 1 ]]; then
  args+=(-drive "if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE.fd"
         -drive "if=pflash,format=raw,file=$out/$name-ovmf-vars.fd")
  # A disk boot needs the firmware to *know* the disk. OVMF orders its boot options from its own NVRAM,
  # and a variables file copied fresh from OVMF_VARS.fd has never seen the installed system: measured
  # here, `-boot order=c` on such a machine still came up as `BdsDxe: starting Boot0001 "UEFI QEMU
  # DVD-ROM"` and booted the ISO, because the installer's GRUB entry (Boot0008, written into the NVRAM
  # during the install) only exists in the variables file of the boot that installed. So a disk boot
  # reuses the variables file of the install unless one already exists for this name.
  if [[ ! -f $out/$name-ovmf-vars.fd ]]; then
    if [[ ${BOOT_ORDER:-d} == c && -n ${VARS_FROM:-} && -f $VARS_FROM ]]; then
      cp "$VARS_FROM" "$out/$name-ovmf-vars.fd"
      echo "   firmware variables taken from $VARS_FROM (a disk boot needs the installer's NVRAM entry)"
    else
      [[ ${BOOT_ORDER:-d} == c ]] && echo "   note: BOOT_ORDER=c with no VARS_FROM - a fresh OVMF_VARS file may boot the ISO instead of the disk"
      cp /usr/share/OVMF/OVMF_VARS.fd "$out/$name-ovmf-vars.fd"
    fi
  fi
fi

if [[ "${USE_GL:-0}" == 1 ]]; then
  args+=(-display egl-headless -device virtio-vga-gl)
else
  args+=(-display none -device virtio-gpu-pci)
fi

# NO_DEFAULTS=1 goes one step past NO_CDROM. Removing the -cdrom argument does not remove the
# optical drive: measured in the guest, `lsblk -d` still lists `sr0 rom 2048 QEMU DVD-ROM` on such
# a boot, because QEMU builds an empty IDE CD-ROM into the machine by default. The configuration
# where no such device exists at all needs -nodefaults, which stops QEMU creating any implicit
# device - so every device this harness relies on must be, and is, named explicitly above.
if [[ "${NO_DEFAULTS:-0}" == 1 ]]; then
  args+=(-nodefaults)
fi

# Written out rather than nested in the echo below. A command substitution inside an
# argument is not checked by bash -n, so a malformed one in the line above ran the whole
# script past its own usage message and died here, at the point of booting.
if [[ "${UEFI:-0}" == 1 ]]; then firmware=UEFI; else firmware=BIOS; fi
# What the machine was given, said exactly. Dropping -cdrom removes the *medium*, not the drive:
# the guest still sees QEMU's default empty IDE CD-ROM unless NO_DEFAULTS=1 is also set, so a line
# claiming "no optical device" here would be a claim this script cannot support.
media_note="medium attached"
if [[ ${#media[@]} == 0 ]]; then
  if [[ "${NO_DEFAULTS:-0}" == 1 ]]; then
    media_note="no medium and no implicit devices (NO_CDROM=1 NO_DEFAULTS=1)"
  else
    media_note="no medium, but QEMU still builds an empty CD-ROM drive (NO_CDROM=1; add NO_DEFAULTS=1 to remove it)"
  fi
fi
echo "== booting $image under $firmware, TCG, serial=$serial_mode, window ${seconds}s, $media_note"
echo "   disk: $disk"

driver=""
if [[ "$serial_mode" == socket ]]; then
  # Started before qemu: the socket exists the moment qemu parses its arguments, and the
  # driver retries until it accepts, so no early boot bytes are handed to nobody.
  python3 "$here/serial-drive.py" "$serial_sock" "$out/$name-serial.log" "$serial_in" \
    > "$out/$name-serial-drive.log" 2>&1 &
  driver=$!
  # Recorded so that a later console session can say plainly that nobody is carrying the serial,
  # instead of typing into an input pipe whose reader died and waiting for a reply that cannot come.
  echo "$driver" > "$out/$name-serial.pid"
  echo "   serial driver pid $driver, send input with: printf 'cmd\n' > $serial_in"
fi

timeout -s INT "$seconds" qemu-system-x86_64 "${args[@]}" > "$out/$name-qemu.log" 2>&1 &
pid=$!
echo "   qemu pid $pid, serial $out/$name-serial.log"
started=$SECONDS
wait "$pid" && rc=0 || rc=$?
if [[ -n "$driver" ]]; then
  wait "$driver" 2>/dev/null || true
fi
# Elapsed, not the window. A run stopped from the host exits 0 and used to report the full window it
# was given ("qemu exited 0 after 2700s window" for a boot that ended in four minutes), which reads
# as a timeout and hides that the machine was shut down by hand.
echo "== qemu exited $rc after $((SECONDS - started))s of the ${seconds}s window"
exit "$rc"
