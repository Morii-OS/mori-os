#!/usr/bin/env bash
# Does the installed system boot when there is nothing in the drive - and when there is no drive?
#
# Run inside the guest by scripts/vm/guest-run.sh, on a machine started as:
#
#   NAME=mori-nodev LOGDIR=/data/mori-p4/vm SERIAL=socket UEFI=1 BOOT_ORDER=c \
#   NO_CDROM=1 NO_DEFAULTS=1 scripts/vm/boot-iso.sh IMAGE DISK SECONDS
#
# Two separate configurations, and they are not the same claim:
#
#   NO_CDROM=1                drops the -cdrom argument. Measured result, and the reason this script
#                             exists: the guest still sees `sr0 rom 2048 QEMU DVD-ROM`, because QEMU
#                             builds an empty IDE CD-ROM into the machine by default. An empty drive,
#                             not a missing one.
#   NO_CDROM=1 NO_DEFAULTS=1  also stops QEMU creating implicit devices. Result: no sr node, no
#                             /proc/sys/dev/cdrom, no optical line in dmesg, and the firmware went
#                             straight to Boot0008 on the disk's shim.
#
# Nothing here is inferred from the host's command line: every claim is read from the booted system,
# and the device table is the point of the exercise. The VERDICT line is written so that it can be
# wrong - it reports an optical device as present whenever one is, which is how the first run of
# this script caught that NO_CDROM alone does not make a drive disappear.
set -u
echo "== no-medium boot evidence, $(date -u '+%Y-%m-%d %H:%M:%S UTC')"

echo "--- the kernel was told to boot this"
tr '\0' ' ' < /proc/1/cmdline 2>/dev/null || cat /proc/cmdline
echo
cat /proc/cmdline

echo "--- what this system says it is (read by the running system itself)"
grep -E '^(ID|NAME|VERSION_ID|PRETTY_NAME)=' /usr/lib/os-release
echo "/etc/os-release: $(readlink /etc/os-release 2>/dev/null || echo 'regular file')"
grep -E '^(ID|BUILD_ID)=' /etc/os-release.debian 2>/dev/null || echo "/etc/os-release.debian: absent"
echo "/etc/mori-release: $([[ -e /etc/mori-release ]] && echo present || echo absent)"

echo "--- block devices, which is what the run is about"
lsblk -d -b -o NAME,TYPE,SIZE,MODEL,VENDOR 2>/dev/null || printf '%s\n' /sys/block/*
roms=$(lsblk -d -n -o TYPE 2>/dev/null | grep -c '^rom$'; true)
shopt -s nullglob
sr_nodes=(/sys/block/sr*)
srdevs=${#sr_nodes[@]}
echo "rom-type block devices: $roms"
echo "sr* block devices:      $srdevs"
if [[ -d /proc/sys/dev/cdrom ]]; then
  cdrom_nodes=(/proc/sys/dev/cdrom/*)
  echo "/proc/sys/dev/cdrom:    present, ${#cdrom_nodes[@]} entries: $(printf '%s ' "${cdrom_nodes[@]##*/}")"
else
  echo "/proc/sys/dev/cdrom:    absent"
fi
# `grep -c` exits 1 when it finds nothing, so the count is captured first and the || only guards the
# capture - writing `$(... || echo 0)` printed the zero twice, which is how the first run looked.
dmesg_roms=$(dmesg 2>/dev/null | grep -c -iE 'cdrom|sr[0-9]|ATAPI.*DVD|DVD/CD'; true)
echo "optical driver in dmesg: $dmesg_roms"
if [[ $roms == 0 && $srdevs == 0 ]]; then
  echo "VERDICT: no optical device exists in this machine"
else
  echo "VERDICT: an optical device IS present ($roms rom, $srdevs sr) - this run did not test the empty-drive case"
fi

echo "--- the root filesystem is the installed disk"
findmnt -no SOURCE,FSTYPE,SIZE,OPTIONS / 2>/dev/null || mount | grep ' / '
lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINT 2>/dev/null | sed 's/^/   | /'
blkid 2>/dev/null | sed 's/^/   | /'

echo "--- boot health"
echo "system state: $(systemctl is-system-running 2>&1)"
echo "failed units: $(systemctl --failed --no-legend --no-pager 2>/dev/null | wc -l)"
echo "display manager cutefish-dm: $(systemctl is-active cutefish-dm 2>&1) / $(systemctl is-enabled cutefish-dm 2>&1)"
echo "display manager sddm:         $(systemctl is-active sddm 2>&1) / $(systemctl is-enabled sddm 2>&1)"
echo "kernel: $(uname -r)"
echo "systemd-analyze:         $(systemd-analyze 2>/dev/null | head -1)"
echo "uptime: $(uptime -p 2>/dev/null)"

echo "--- package state on the disk"
echo "dpkg installed: $(dpkg-query -W -f='${Package}\n' 2>/dev/null | wc -l)"
echo "not-installed-state lines: $(dpkg-query -W -f='${db:Status-Status}\n' 2>/dev/null | grep -vc '^installed$' || true)"
echo "cutefish-installer on this system: $(dpkg-query -W -f='${Status}' cutefish-installer 2>/dev/null || echo 'no dpkg entry')"
echo "count cutefish-*: $(dpkg-query -W -f='${Package}\n' 2>/dev/null | grep -c '^cutefish-')"
echo "count mori-*:     $(dpkg-query -W -f='${Package}\n' 2>/dev/null | grep -c '^mori-')"

echo "--- the installer's own record, from the disk it wrote"
for f in /var/log/installer/cutefish-installer.log /var/log/cutefish-installer.log; do
  if [[ -e $f ]]; then echo "$f: $(wc -l < "$f") lines, $(stat -c '%a %s %y' "$f")"; else echo "$f: absent"; fi
done
grep -c 'grub-install' /var/log/installer/cutefish-installer.log 2>/dev/null | sed 's/^/grub-install lines in the log: /'
grep -o 'bootloader-id=[a-z-]*' /var/log/installer/cutefish-installer.log 2>/dev/null | sort -u | sed 's/^/   /'

echo "--- ESP contents, read from the mounted filesystem"
for esp in /boot/efi/EFI/*; do [[ -d $esp ]] && echo "   efi dir: ${esp##*/}"; done
grep -h 'linux' /boot/efi/EFI/*/grub.cfg 2>/dev/null | head -3 | sed 's/^/   /'

echo "MORI_NOCD_EVIDENCE_DONE"
