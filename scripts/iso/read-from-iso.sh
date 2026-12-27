#!/usr/bin/env bash
# Read a file out of a built ISO image, from the host, without booting anything.
#
# check-iso.sh proves the image from the outside - partition table, kernel presence, package count. It
# cannot answer "what does this line of the shipped file actually say", and some claims only that
# answers: whether the session entry in the image names Mori OS, whether a polkit policy in the image
# still says allow_active. The live-build chroot is not such an answer either, because a chroot can be
# from any build; this reads the bytes of the image under test.
#
# The squashfs inside a Debian ISO is a nested filesystem, and neither 7z nor unsquashfs can seek
# through the outer ISO into it, so the squashfs is copied out first. That copy is as large as the
# squashfs, and is removed again on the way out unless KEEP=1.
#
#   read-from-iso.sh ISO PATH [PATH...]        # cat each path out of the image
#   LIST=1 read-from-iso.sh ISO '/'            # list the tree instead
#
# Requires: 7z, unsquashfs. Exit code: 0 if every requested path was found, 1 otherwise.
#
# Symlinks are resolved INSIDE the image, never against the host. This is not a detail: Debian's
# /etc/os-release is a symlink to the absolute path /usr/lib/os-release, so a plain `cat "$root/$p"`
# follows it to the build host's own /usr/lib/os-release. On this host that is Ubuntu 22.04, and the tool
# cheerfully printed a Ubuntu identity as a measurement of a Mori image. `[ -e ... ]` passes too, because
# the host file exists. Any absolute symlink in a squashfs is therefore a path out of the tree unless the
# reader refuses to leave it.
set -uo pipefail

iso=${1:?usage: read-from-iso.sh ISO PATH [PATH...]}
shift
[ $# -ge 1 ] || { echo "no path given" >&2; exit 2; }
[ -r "$iso" ] || { echo "cannot read $iso" >&2; exit 2; }

work=$(mktemp -d "${TMPDIR:-/tmp}/isoread.XXXXXX")
sq="$work/filesystem.squashfs"
root="$work/root"
trap '[ "${KEEP:-0}" = 1 ] || rm -rf "$work"' EXIT

# Find the squashfs inside the ISO. Debian live images keep it at live/filesystem.squashfs; a plain
# install ISO puts it under install/ or dists/. Several means several candidate offsets to try.
mapfile -t sqs < <(7z l "$iso" 2>/dev/null | awk '$NF ~ /\.squashfs$/ {print $NF}')
[ ${#sqs[@]} -gt 0 ] || { echo "no squashfs found in $iso" >&2; 7z l "$iso" >&2 2>/dev/null; exit 1; }
echo "squashfs in image: ${sqs[*]}" >&2

found=0
missing=0
for entry in "${sqs[@]}"; do
    7z e -y -bso0 -bsp0 -o"$work" "$iso" "$entry" >/dev/null 2>&1 || continue
    [ -s "$sq" ] || continue
    if [ "${LIST:-0}" = 1 ]; then
        unsquashfs -l -q "$sq" "$@" 2>/dev/null | sed -e "s#$sq#/#" -e 's#^squashfs-root/#/#' | sort -u
    else
        for p in "$@"; do
            path=$p hops=0 printed=no
            while :; do
                hops=$((hops + 1))
                if [ "$hops" -gt 6 ]; then
                    echo "-- $p: symlink chain longer than 6 hops, giving up" >&2
                    break
                fi
                unsquashfs -q -f -dest "$root" "$sq" "${path#/}" >/dev/null 2>&1
                if [ -L "$root$path" ]; then
                    tgt=$(readlink "$root$path")
                    case $tgt in
                        *..*) echo "-- $path -> $tgt (symlink) - target contains '..', refusing to resolve" >&2; break ;;
                        /*) ;;
                           *) tgt="$(dirname "$path")/$tgt" ;;
                    esac
                    echo "-- $path -> $tgt (symlink inside the image)"
                    path=$tgt
                    continue
                fi
                if [ -e "$root$path" ]; then
                    [ "$path" = "$p" ] && echo "-- $p" || echo "-- $p (content read from $path, inside the image)"
                    cat "$root$path"
                    printed=yes
                fi
                break
            done
            if [ "$printed" = yes ]; then
                found=$((found + 1))
            else
                echo "-- $p: NOT IN IMAGE" >&2
                missing=$((missing + 1))
            fi
        done
    fi
    break
done

if [ "${LIST:-0}" = 1 ]; then
    exit 0                                        # listing mode judges nothing; the caller reads it
fi
echo "== $found path(s) read, $missing missing" >&2
[ "$missing" -eq 0 ] || exit 1
[ "$found" -gt 0 ] || exit 1
