#!/usr/bin/env bash
# Creates one disposable virtual disk for an installation test.
#
# Every constraint in the Phase 4 brief comes together here. The installer formats and
# overwrites whatever disk it is given, so the disk must be a file that means nothing, on a
# path nothing else uses: never a host partition, never a loop device, never a real disk.
# This also runs into a second, harder limit - loop devices do not work on this host at all
# (losetup fails with "failed to set up loop device: No such file or directory", and the
# loop module is not present), so nothing here can attach a disk image to the host and
# inspect it with fsck, kpartx or parted. The image is written by qemu-img, filled by the
# guest, and read back only through qemu tools - qemu-nbd needs a block device too, so even
# that path is closed. What the installed system contains is therefore established by
# booting it and asking it, not by mounting it from outside.
#
# qcow2 rather than raw: a sparse image so a 24 GB virtual disk costs what the install
# writes, and it carries snapshots, which is how the same disk is booted again after a
# change without reinstalling.
set -Eeuo pipefail
path=${1:?usage: make-disk.sh PATH [SIZE]}
size=${2:-24G}
[[ $path == /data/mori-p4/vm/* ]] || { echo "refusing to create a disk outside /data/mori-p4/vm: $path" >&2; exit 1; }
[[ $path != *.iso ]] || { echo "that looks like an image, not a disk" >&2; exit 1; }
rm -f "$path"
qemu-img create -f qcow2 "$path" "$size"
ls -l "$path"; qemu-img info "$path" | sed -n '1,6p'
