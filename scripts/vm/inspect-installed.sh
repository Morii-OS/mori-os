#!/usr/bin/env bash
# Reads back what the installer actually wrote, from a live session, and makes the installed system
# reachable over this host's only console.
#
# Why from a live boot rather than by booting the installed disk: the installer's GRUB configuration
# comes from Debian's default /etc/default/grub, which puts no `console=` on the kernel command line,
# so an installed Mori system boots silently on a machine whose only display is a serial port - and
# systemd starts serial-getty@ttyS0 only when the kernel says ttyS0 is a console. That is a finding in
# its own right (a real machine has a screen; this validation host has one serial line and no KVM), and
# it has to be separated from "the install failed", which is what it looks like from the outside.
#
# So this script does two things, in this order:
#
#   1. EVIDENCE - the install run itself never printed a marker, because the live guest was suspended
#      out from under it at 19:48 (QEMU reported "paused (suspended)" and the disk stopped being
#      written). Whether the installer finished is therefore answered from the target disk: the Mori
#      root partition, its os-release, the account the installer was asked to create, the package
#      database, fstab, the bootloader files, and the installer's own log.
#   2. ACCESS - append console=ttyS0 to the installed kernel command lines in the *generated*
#      grub.cfg only, and drop a marker file recording that a validation harness edited this file.
#      /etc/default/grub is left alone, so a real `update-grub` on the installed system reproduces the
#      shipped behaviour rather than this harness's workaround.
#
# Nothing here formats, writes to, or deletes a partition. The only file changed is
# /boot/grub/grub.cfg inside the disposable qcow2, and every change is printed before it is made.
set -uo pipefail

root=${ROOT_PARTITION:-}
say() { printf '%s %s\n' "$(date -u +%H:%M:%S)" "$*"; }
die() { say "MORI_INSPECT_FAILED $1"; exit 1; }

say "== reading the installed system back, $(date -u '+%F %T UTC')"

# The previous live run stopped printing at 19:47:56, 8 seconds before the installer wrote its final log
# line on the target, and the host never saw an exit marker. The cause was never established from the guest
# side - it stopped talking - so nothing here claims one; what is claimed is that the target disk shows the
# job finished. Before anything else is done on a console here, sleep is taken away from the machine so a
# long inspection cannot lose its transcript the same way; it is a live-session setting in a disposable VM,
# not a change to any image.
systemctl mask --quiet sleep.target suspend.target hibernate.target hybrid-sleep.target 2>/dev/null \
    && say "sleep targets masked for this live session" || say "could not mask sleep targets"
say "power-key/lock handling: $(busctl --no-pager get-property org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager HandleSuspendKey 2>&1 | head -1)"

part="$root"
if [[ -z $part ]]; then
    part=$(findfs LABEL=Mori 2>/dev/null || true)
fi
[[ -n $part ]] || { lsblk -o NAME,SIZE,FSTYPE,LABEL,TYPE -n; die "the target disk carries no partition labelled Mori"; }
say "root partition: $part"
lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINT -n "$part" || true

mkdir -p /mnt/installed
mount -o ro "$part" /mnt/installed || die "could not mount $part read-only"

# A mounted tree's absolute symlinks resolve against the RUNNING system, not against the mount point.
# Debian's /etc/os-release is exactly such a link (-> /usr/lib/os-release), so `grep /mnt/installed/etc/os-release`
# here would have read the live system's identity and reported it as the installed system's - and the live
# system says Mori too, so it would have looked like confirmation of the thing it proved nothing about.
# mnt_read resolves up to six hops, always inside $mnt.
mnt=/mnt/installed
mnt_read() { # path-inside-the-installed-system
    local p=$1 tgt hops=0
    while :; do
        hops=$((hops + 1))
        [ "$hops" -le 6 ] || { say "REFUSING $p: symlink chain longer than 6"; return 1; }
        if [ -L "$mnt$p" ]; then
            tgt=$(readlink "$mnt$p")
            case $tgt in
                *..*) say "REFUSING $p: target $tgt contains '..' - refusing to guess"; return 1 ;;
                /*) ;;
                   *) tgt="$(dirname "$p")/$tgt" ;;
            esac
            say "$p -> $tgt (resolved inside $mnt)"
            p=$tgt
            continue
        fi
        [ -e "$mnt$p" ] || return 1
        printf '%s\n' "source: $mnt$p"
        cat "$mnt$p"
        return 0
    done
}

echo "---- /etc/os-release ----"
mnt_read /etc/os-release | grep -E '^(NAME|VERSION|VERSION_ID|ID|VERSION_CODENAME|PRETTY_NAME|IMAGE_ID|SUPPORT_END)=' \
    || echo "MISSING"
echo "---- /usr/lib/os-release ----"
mnt_read /usr/lib/os-release | grep -E '^(NAME|VERSION_ID|ID|ID_LIKE|PRETTY_NAME|BUILD_ID|IMAGE_ID)=' \
    || echo "MISSING"
echo "---- /etc/os-release.debian (what mori-release moved aside) ----"
mnt_read /etc/os-release.debian | grep -E '^(NAME|ID|VERSION_ID|BUILD_ID|IMAGE_ID)=' || echo "MISSING"

echo "---- /etc/mori-release ----"
cat /mnt/installed/etc/mori-release 2>/dev/null || echo "(absent)"
echo "---- accounts ----"
awk -F: '($3>=1000 || $1=="mori") && $1!="nobody" {print $1" uid="$3" shell="$7}' /mnt/installed/etc/passwd
echo "---- hostname ----"
cat /mnt/installed/etc/hostname 2>/dev/null || echo "(absent)"
echo "---- fstab ----"
cat /mnt/installed/etc/fstab 2>/dev/null || echo "(absent)"
echo "---- dpkg ----"
say "installed packages: $(grep -c '^Package: ' /mnt/installed/var/lib/dpkg/status 2>/dev/null || echo 0)"
say "mori-* packages: $(grep '^Package: ' /mnt/installed/var/lib/dpkg/status 2>/dev/null | grep -c 'mori-')"
# The count above matches any name containing "mori-", and the per-package grep below can only answer
# for names this script guesses. What actually matters is which Mori packages the installed system
# carries and under what names, so the whole set is printed rather than sampled.
say "packages named mori-* or cutefish-* in the installed system:"
awk '/^Package: /{p=$2} /^Version: /{if (p ~ /^(mori|cutefish)/) print "  " p " " $2; p=""}' \
    /mnt/installed/var/lib/dpkg/status 2>/dev/null | head -40
for p in mori-compositor mori-session mori-settings mori-files mori-terminal mori-calculator mori-text-editor cutefish-installer; do
    say "  $p: $(grep -m1 "^Package: $p\$" -A1 /mnt/installed/var/lib/dpkg/status 2>/dev/null | tail -1 || echo ABSENT)"
done
echo "---- boot files ----"
ls -l /mnt/installed/boot/ 2>/dev/null | head -8
ls -l /mnt/installed/boot/grub/ 2>/dev/null | head -6
echo "---- kernel command lines in grub.cfg ----"
grep -n "^\s*linux" /mnt/installed/boot/grub/grub.cfg 2>/dev/null | head -8 || echo "no grub.cfg"
echo "---- sessions and display manager ----"
ls /mnt/installed/usr/share/wayland-sessions/ 2>/dev/null || echo "(no wayland-sessions)"
say "sddm enabled: $(ls /mnt/installed/etc/systemd/system/display-manager.service 2>/dev/null || readlink -f /mnt/installed/lib/systemd/system/display-manager.service 2>/dev/null || echo unknown)"
echo "---- installer's own log, as written to the target ----"
# daemon/installjob.cpp:567 copyLog() puts it in /var/log/installer/, not /var/log/, and it is the
# second-to-last statement of the job (installjob.cpp:139), so its presence with a late timestamp is the
# proof an interrupted console cannot supply. The first version of this loop checked only the wrong path
# and reported "absent" for an installation that had in fact finished - mori-inst4 read 385 lines dated
# 19:48:04 out of the correct one.
for f in /mnt/installed/var/log/installer/cutefish-installer.log /mnt/installed/var/log/cutefish-installer.log /var/log/cutefish-installer.log; do
    if [[ -f $f ]]; then
        say "$f: $(wc -l < "$f") line(s), written $(stat -c %y "$f" 2>/dev/null || echo unknown)"
    else
        say "$f: absent"
    fi
done
tail -12 /mnt/installed/var/log/installer/cutefish-installer.log 2>/dev/null | cut -c1-160
tail -12 /mnt/installed/var/log/cutefish-installer.log 2>/dev/null | cut -c1-160
echo "---- dpkg log tail (did package work complete?) ----"
tail -4 /mnt/installed/var/log/dpkg.log 2>/dev/null | cut -c1-140
echo "---- last thing apt recorded ----"
grep -c . /mnt/installed/var/log/apt/history.log 2>/dev/null || echo "(no apt history)"
umount /mnt/installed || say "warning: could not unmount"

# Access step. The ESP is mounted only to list what the installer put there; nothing is changed on it.
say "looking for the EFI system partition..."
esp=$(lsblk -n -o NAME,FSTYPE | awk '$2=="vfat"{print "/dev/"$1; exit}')
if [[ -n $esp ]]; then
    mkdir -p /mnt/esp && mount -o ro "$esp" /mnt/esp 2>/dev/null && { echo "---- ESP ----"; find /mnt/esp -maxdepth 3 | head -20; umount /mnt/esp; } || say "ESP could not be mounted read-only"
fi

if [[ ${WRITE_CONSOLE:-0} == 1 ]]; then
    say "appending console=ttyS0 to the installed kernel command lines"
    mount -o remount,rw "$part" /mnt/installed 2>/dev/null || { mkdir -p /mnt/installed; mount "$part" /mnt/installed || die "could not mount rw"; }
    cfg=/mnt/installed/boot/grub/grub.cfg
    [[ -f $cfg ]] || { umount /mnt/installed 2>/dev/null; die "no $cfg to change"; }
    cp "$cfg" "$cfg.mori-harness-backup"
    note=/mnt/installed/etc/mori-validation-harness.note
    { printf '# scripts/vm/inspect-installed.sh appended console=ttyS0 to the kernel command lines in\n'
      printf '# /boot/grub/grub.cfg of this disposable validation VM, because the host driving it has a\n'
      printf '# serial console and no screen. /etc/default/grub is as the installer wrote it.\n'; } > "$note"
    sed -i -E '/^[[:space:]]*linux[[:space:]]/ { /console=ttyS0/! s/$/ console=ttyS0/ }' "$cfg"
    say "command lines now:"
    grep -n "^\s*linux" "$cfg" | head -6
    sync
    umount /mnt/installed || say "warning: could not unmount after the edit"
else
    say "WRITE_CONSOLE=0: nothing was changed on the disk"
fi
say MORI_INSPECT_DONE
