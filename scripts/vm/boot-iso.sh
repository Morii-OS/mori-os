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
#   boot-iso.sh IMAGE DISK [SECONDS]
set -Eeuo pipefail

image=${1:?usage: boot-iso.sh IMAGE DISK [SECONDS]}
disk=${2:?usage: boot-iso.sh IMAGE DISK [SECONDS]}
seconds=${3:-900}
name=${NAME:-mori-boot}
out=${LOGDIR:-/data/mori-p4/vm}
mkdir -p "$out"

# TCG, because there is no /dev/kvm to ask for KVM. -cpu max gives the emulated CPU the
# widest feature set QEMU can offer, which is closest to a modern x86 machine; -smp 4 and
# -m 3072 match what a real install of this desktop needs, not what is comfortable here.
args=(
  -name "$name"
  -machine q35,accel=tcg
  -cpu max
  -smp 4
  -m "${MEMORY:-3072}"
  -drive "if=virtio,file=$disk"
  -cdrom "$image"
  -boot order=d
  -device virtio-net-pci,netdev=n0 -netdev "user,id=n0,hostfwd=tcp::2222-:22"
  -serial "file:$out/$name-serial.log"
  -monitor "unix:$out/$name-qemu.sock,server,nowait"
  -virtfs "local,path=$out,mount_tag=morishare,security_model=none"
  -no-reboot
)

# OVMF for the UEFI path; the BIOS path is the same image with SeaBIOS, and which one the
# image supports is one of the things being measured rather than assumed.
if [[ "${UEFI:-0}" == 1 ]]; then
  args+=(-drive "if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE.fd"
         -drive "if=pflash,format=raw,file=$out/$name-ovmf-vars.fd")
  [[ -f $out/$name-ovmf-vars.fd ]] || cp /usr/share/OVMF/OVMF_VARS.fd "$out/$name-ovmf-vars.fd"
fi

if [[ "${USE_GL:-0}" == 1 ]]; then
  args+=(-display egl-headless -device virtio-vga-gl)
else
  args+=(-display none -device virtio-gpu-pci)
fi

# Written out rather than nested in the echo below. A command substitution inside an
# argument is not checked by bash -n, so a malformed one in the line above ran the whole
# script past its own usage message and died here, at the point of booting.
if [[ "${UEFI:-0}" == 1 ]]; then firmware=UEFI; else firmware=BIOS; fi
echo "== booting $image under $firmware, TCG, ${seconds}s"
timeout -s INT "$seconds" qemu-system-x86_64 "${args[@]}" > "$out/$name-qemu.log" 2>&1 &
pid=$!
echo "   qemu pid $pid, serial $out/$name-serial.log"
wait "$pid" && rc=0 || rc=$?
echo "== qemu exited $rc after ${seconds}s window"
exit "$rc"
