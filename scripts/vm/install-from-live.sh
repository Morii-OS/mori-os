#!/usr/bin/env bash
# Runs Mori's installer service from inside the live session, on the console.
#
# A thin guest-side wrapper, for one reason: install-in-guest.sh has to be reached by the console
# harness, and the harness transfers a single script. The installer itself is not modified or wrapped
# here - this only says which disk to install onto and where the new account's password comes from.
#
# The disk is the qcow2 file the host created with scripts/vm/make-disk.sh and attached as the VM's
# only block device. Nothing on this host is touched: the installer formats /dev/vda, which is a
# throwaway image inside /data/mori-p4/vm.
#
# PASSWORD_FILE points at a file in the 9p share the host put there for this run. It is read inside the
# guest, so the secret is never typed at the console and never lands in the transcript - the terminal
# echoes the literal `$(cat ...)` from the line the harness typed, not its expansion.
set -uo pipefail

share=${SHARE_DIR:-/mnt/share}
disk=${INSTALL_DISK:-/dev/vda}
script=${INSTALL_SCRIPT:-install-in-guest.sh}

[[ -f $share/$script ]] || { echo "MORI_INSTALL_FAILED no $script in $share"; exit 1; }
export PASSWORD_FILE=$share/install-pass
[[ -f $PASSWORD_FILE ]] || { echo "MORI_INSTALL_FAILED no installation password at $PASSWORD_FILE"; exit 1; }

echo "== installing from the live session, $(date -u '+%F %T UTC')"
echo "   disk=$disk  installer=$script  password from $PASSWORD_FILE ($(wc -c < "$PASSWORD_FILE") bytes, not printed)"
echo "   live medium: $(ls -d /run/live/medium 2>/dev/null || echo ABSENT)"
echo "   squashfs: $(ls -l /run/live/medium/live/filesystem.squashfs 2>/dev/null || echo ABSENT)"
echo "   installer service file: $(ls /usr/share/dbus-1/system-services/org.cutefish.Installer.service 2>/dev/null || echo ABSENT)"
echo "   installer unit: $(systemctl is-enabled cutefish-installer 2>&1 | head -1), $(systemctl is-active cutefish-installer 2>&1 | head -1)"
echo "   installer binary: $(command -v cutefish-installer || echo absent)"
echo "   polkit action present: $(grep -c 'org.cutefish.installer.install' /usr/share/polkit-1/actions/*.policy 2>/dev/null | awk -F: '{s+=$2} END{print s+0}')"
echo "   disks: $(lsblk -b -o NAME,SIZE,TYPE,MODEL -n 2>/dev/null | tr '\n' ';')"

# TIMEOUT is the installer's own deadline for the job, in seconds; a squashfs copy of ~1.7 GB under TCG
# with no hardware virtualisation is not a thirty-second operation, and a run that gives up early would
# report an install as failed when it is merely slow.
TIMEOUT=${INSTALL_TIMEOUT:-5400} bash "$share/$script" "$disk"
