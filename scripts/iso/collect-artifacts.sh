#!/usr/bin/env bash
# Collects the artifacts the Phase 4 brief asks for from one built image.
#
#   collect-artifacts.sh ISO [ARTIFACT_DIR]
#
# The point of doing this in a script rather than by hand is that every number in the
# validation report then has a command behind it that someone else can run. An artifact
# assembled with copy-and-paste cannot be re-checked when the image is rebuilt.
#
# Nothing here publishes or uploads anything: the output is a directory of files beside the
# ISO. Mori has no download site, and inventing one would put a false statement about the
# project into the delivered artifacts.
#
# Loop devices do not work on the host this runs on (`losetup` fails, the module is absent),
# so the image is read with unsquashfs and xorriso rather than mounted, and the package
# database is extracted rather than queried through a chroot. The file names xorriso prints
# are quoted, and the quotes are part of its output rather than of the name.
set -Eeuo pipefail

iso=${1:?usage: collect-artifacts.sh ISO [ARTIFACT_DIR]}
out=${2:-$(dirname "$iso")/artifacts}
[[ -f $iso ]] || { echo "no image at $iso" >&2; exit 1; }
for tool in xorriso unsquashfs sha256sum python3; do
  command -v "$tool" > /dev/null || { echo "missing tool: $tool" >&2; exit 1; }
done

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# The archive the image installed from. iso/build.sh is handed the apt line; the same suite's
# Packages index has to be readable here or "built by Mori" would be a guess taken from package
# names - and wave 1 renamed only five of them, so names say nothing.
mori_packages=${MORI_PACKAGES:-}
dsc_dir=${MORI_DSC_DIR:-}
build_log=${MORI_BUILD_LOG:-}
work=$(mktemp -d /tmp/mori-artifacts.XXXXXX)
trap 'rm -rf "$work"' EXIT

mkdir -p "$out"
base=$(basename "$iso" .iso)
artifacts=()
record () { artifacts+=("$1"); echo "  $1"; }

echo "== SHA-256 =="
if [[ ! -s "$iso.sha256" ]]; then
  (cd "$(dirname "$iso")" && sha256sum "$(basename "$iso")") > "$iso.sha256"
fi
cp "$iso.sha256" "$out/$base.sha256"
cat "$out/$base.sha256"
record "$base.sha256"

echo "== image validation (check-iso.sh) =="
"$here/../vm/check-iso.sh" "$iso" "$work/isocheck" > "$out/$base-iso-validation.txt" 2>&1 && iso_rc=0 || iso_rc=$?
tail -4 "$out/$base-iso-validation.txt"
echo "check-iso.sh exit $iso_rc" >> "$out/$base-iso-validation.txt"
record "$base-iso-validation.txt (check-iso.sh exit $iso_rc)"

echo "== package database =="
sq=$(xorriso -indev "$iso" -find /live -maxdepth 1 -name '*.squashfs' 2>/dev/null | head -1 || true)
sq=${sq#\'}; sq=${sq%\'}
[[ -n $sq ]] || { echo "the image holds no /live/*.squashfs" >&2; exit 1; }
echo "  squashfs: $sq"
mkdir -p "$work/root"
xorriso -osirrox on -indev "$iso" -extract "$sq" "$work/root/filesystem.squashfs" > /dev/null 2>&1 || true
root=$work/root/filesystem.squashfs
[[ -s $root ]] || { echo "could not copy the squashfs out of the image" >&2; exit 1; }

mkdir -p "$work/rootfs"
unsquashfs -no-progress -q -f -d "$work/rootfs" "$root" /var/lib/dpkg/status 2>/dev/null || true
status=$work/rootfs/var/lib/dpkg/status
[[ -s $status ]] || { echo "the image carries no dpkg status file" >&2; exit 1; }
echo "  $(grep -c '^Status: install ok installed' "$status" || true) installed packages recorded"

[[ -s $mori_packages ]] || {
  echo "MORI_PACKAGES must name the Packages index of the suite the image installed from;" >&2
  echo "without it the manifest cannot say which packages Mori built, as opposed to Debian." >&2
  exit 1
}
[[ -d $dsc_dir ]] || { echo "MORI_DSC_DIR must name the directory of .dsc files that were built" >&2; exit 1; }

python3 "$here/image-manifest.py" --status "$status" --mori-packages "$mori_packages" \
  --dsc-dir "$dsc_dir" --outdir "$out"
cp "$status" "$out/$base-dpkg-status"
record "package-manifest.tsv"
record "dependency-report.md"
record "source-provenance.tsv"
record "$base-dpkg-status (the database the manifest was read from)"

echo "== files in the image =="
unsquashfs -no-progress -q -l "$root" 2>/dev/null | sed -e 's|^squashfs-root||' | grep -v '^$' \
  > "$out/$base-file-list.txt" || true
echo "  $(wc -l < "$out/$base-file-list.txt") paths"
record "$base-file-list.txt"

echo "== build log =="
if [[ -n $build_log && -f $build_log ]]; then
  cp "$build_log" "$out/$base-build.log"
  record "$base-build.log"
else
  echo "  MORI_BUILD_LOG is not set to a file: the build log is not collected here."
  echo "  It is not replaced with a summary - an artifact that claims to be a log has to be one."
fi

echo "== ${#artifacts[@]} artifacts in $out =="
printf '  %s\n' "${artifacts[@]}"
