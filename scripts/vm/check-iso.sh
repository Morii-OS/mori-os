#!/usr/bin/env bash
# Validates a Mori OS image without mounting it.
#
# The Phase 4 brief asks for an ISO that has been booted, and booting is the job of boot-iso.sh.
# Before that is worth doing, the image has to be the image we think we built: a hybrid medium
# with the boot loader files, the boot arguments, the squashfs, and - inside the squashfs - the
# files the installed system will be made of.
#
# Loop devices do not work on this host (`losetup` fails; the module is not present), so the usual
# way of looking inside an ISO - mount it, or kpartx it - is unavailable. Everything here goes
# through tools that read the medium as a file instead: `xorriso` for the ISO9660 tree and the
# Joliet/El Torito metadata, `unsquashfs` for the filesystem image, which lists and extracts
# without a mount. That also means these checks are the only inspection possible of an image before
# it is booted, which is why they are strict about names.
#
#   scripts/vm/check-iso.sh IMAGE [WORKDIR]
#
# Exit 0 means every check passed. A check that cannot be made - a missing tool, a path absent from
# the image - is a failure, not a skip: an unverified image is not a validated one.
set -Eeuo pipefail

img=${1:?usage: check-iso.sh IMAGE [WORKDIR]}
work=${2:-/data/mori-p4/vm/iso-check}
[[ -f $img ]] || { echo "no image at $img" >&2; exit 1; }
mkdir -p "$work"

for tool in xorriso unsquashfs sha256sum; do
  command -v "$tool" > /dev/null || { echo "missing tool: $tool" >&2; exit 1; }
done

fail=0
pass=0
ok()   { printf 'ok   %s\n' "$1"; pass=$((pass + 1)); }
bad()  { printf 'FAIL %s\n' "$1"; fail=$((fail + 1)); }
note() { printf '     %s\n' "$1"; }

# have <path>: is that path in the ISO's Rock Ridge tree? xorriso quotes what -find prints, and the
# quotes are part of its output rather than of the name, so they come off before the path is used.
have() { [[ -n $(xorriso -indev "$img" -find "$1" -maxdepth 1 2>/dev/null || true) ]]; }

# unquote <path-as-xorriso-printed-it>: strip the surrounding quotes from one -find result.
unquote() { local p=$1; printf '%s' "${p#\'}" | sed "s/'\$//"; }

# iso_get <iso-file> <dest-file>: copy one file out of the image. -osirrox on is required: xorriso
# refuses image-to-disk copies by default as a safety measure, and without it every extraction here
# fails with "image-to-disk copies are not enabled by option -osirrox" and the check reports a
# missing file rather than a missing tool. The destination is a file path, not a directory: passing
# a directory fails with "Attempt to replace DISK directory ... by ISO file".
iso_get() { xorriso -osirrox on -indev "$img" -extract "$1" "$2" > /dev/null 2>&1 || true; }

echo "== the medium =="
size=$(stat -c %s "$img")
# A live image with a desktop, a kernel and a squashfs is not going to be small. The floor is here
# to catch a build that wrote an ISO containing nothing but the boot loader, which is a thing that
# has happened to live-build when the chroot stage failed and was noticed only at boot time.
if (( size > 300 * 1024 * 1024 )); then
  ok "image is $size bytes ($(awk -v s="$size" 'BEGIN{printf "%.1f", s/1024/1024/1024}') GiB)"
else
  bad "image is only $size bytes, which is too small to hold a desktop"
fi
printf '%s  %s\n' "$(sha256sum "$img" | cut -d' ' -f1)" "$(basename "$img")" | tee "$img.sha256"
ok "SHA-256 recorded at $img.sha256"

# The hybrid MBR: the first sector ends in 55aa, which is what makes the same file boot from a USB
# stick as well as from a DVD or an EFI shell. isohybrid is not installed on this host, so this is
# read from the bytes rather than asserted from the build log.
mbr=$(od -An -tx1 -j 510 -N 2 "$img" | tr -d ' ')
if [[ $mbr == "55aa" ]]; then
  ok "first sector carries the MBR boot signature ($mbr), so the image is hybrid"
else
  bad "no MBR boot signature in the first sector (read '$mbr', expected '55aa')"
fi

echo
echo "== the ISO9660 tree =="
# The identity fields live in the Primary Volume Descriptor at sector 16 (byte offset 32768). The
# offsets below are not taken from a table: they were measured on images written by `xorriso -as
# mkisofs`, which is what live-build calls, with four distinct strings in the four options live-build
# passes. It matters that they were measured, because the names do not line up: live-build sends
# --iso-preparer through -p (which lands at 446, the ECMA publisher slot), --iso-application through
# -A (574, the ECMA data-preparer slot), and --iso-publisher through -publisher (318). A check written
# from the standard's field names would read the wrong bytes and report the wrong thing, and would
# still look plausible because the fields are space padded.
volume=$(dd if="$img" bs=1 skip=32808 count=32 status=none 2>/dev/null | tr -d '\0 ' || true)
publisher=$(dd if="$img" bs=1 skip=33086 count=128 status=none 2>/dev/null | tr -d '\0 ' || true)
preparer=$(dd if="$img" bs=1 skip=33214 count=128 status=none 2>/dev/null | tr -d '\0 ' || true)
application=$(dd if="$img" bs=1 skip=33342 count=128 status=none 2>/dev/null | tr -d '\0 ' || true)
note "volume='$volume' publisher='${publisher:0:40}' preparer='${preparer:0:40}' application='$application'"
# An image that still names Cutefish here is the cosmetic-rename defect this phase is explicitly not
# supposed to ship, and it is visible to anyone who runs `xorriso -toc` on the file. All four fields are
# searched, because live-build's names and the standard's do not agree on which is which.
if [[ ${volume,,}${publisher,,}${preparer,,}${application,,} == *cutefish* ]]; then
  bad "the medium identifies itself as Cutefish somewhere in its volume descriptor"
elif [[ ${volume,,} == mori* ]]; then
  ok "volume id reads '$volume'"
else
  bad "volume id reads '${volume:-none}' - not a Mori-labelled medium"
fi
if [[ ${publisher,,} == *mori* ]]; then
  ok "publisher reads '$publisher'"
else
  bad "publisher reads '${publisher:-none}' - live-build's Debian Live default was left in place"
fi
if [[ ${application,,} == *mori* ]]; then
  ok "application reads '$application'"
else
  bad "application reads '${application:-none}' - live-build's 'Debian Live' default was left in place"
fi
# The preparer is the tool that built the image, and live-build's default says so. It is left alone on
# purpose; this only records that the string is what it should be and not somebody else's project.
if [[ ${preparer,,} == *live-build* ]]; then
  ok "preparer names the build tool: '${preparer:0:60}'"
else
  bad "preparer reads '${preparer:-none}' - not the live-build string expected"
fi
# El Torito boot catalogue: a real hybrid ISO must have one. -report_el_torito as_mkisofs prints
# the mkisofs options that would recreate it; an image with no boot entries prints nothing useful.
eltor=$(xorriso -indev "$img" -report_el_torito as_mkisofs 2>/dev/null || true)
if grep -qE '^\-(b|e) ' <<< "$eltor"; then
  ok "El Torito boot catalogue present: $(grep -E '^\-(b|e) ' <<< "$eltor" | tr '\n' ' ')"
else
  bad "no El Torito boot catalogue found, so the image cannot boot as an optical disc or EFI medium"
fi

# Paths live-build is expected to produce. Names are matched by glob because the kernel and initrd
# carry the kernel version.
for path in /live /boot /EFI /isolinux; do
  have "$path" && ok "$path present" || bad "$path missing from the image"
done
sq=$(unquote "$(xorriso -indev "$img" -find /live -maxdepth 1 -name '*.squashfs' 2>/dev/null | head -1 || true)")
[[ -n $sq ]] && ok "squashfs at $sq" || { bad "no squashfs under /live"; }
for pat in vmlinuz initrd; do
  hit=$(xorriso -indev "$img" -find / -name "*$pat*" 2>/dev/null | head -3 | tr '\n' ' ' || true)
  [[ -n $hit ]] && ok "$pat present: $hit" || bad "no $pat anywhere in the image"
done
for efi in /EFI/BOOT/BOOTX64.EFI /EFI/boot/bootx64.efi; do
  have "$efi" && { ok "EFI loader at $efi"; found_efi=1; break; }
done
[[ ${found_efi:-} == 1 ]] || bad "no EFI loader in the image, so it cannot boot a UEFI machine"

echo
echo "== the boot entries =="
# The append line is where the live system's username and hostname are set. Everything downstream -
# autologin, the session, the installer's own idea of who is asking - reads these, and a wrong value
# here looks exactly like a broken display manager when the machine is booted.
#
# Which file that line is in has to be measured rather than assumed. `isolinux.cfg` - both the one
# live-build generates and the one Mori ships under iso/config/bootloaders - is a four-line wrapper
# whose only content is `include menu.cfg`; the labels and appends live in `menu.cfg`. Grepping
# isolinux.cfg alone fails on every real image, which is what happened when this script was run
# against a live-build build for the first time. So the whole isolinux config set is extracted and
# searched, and the report says which file carried each option.
mkdir -p "$work/boot"

# Each option is matched as a whole word, and only on a line that passes options to the kernel.
# Both halves of that were learned from the rehearsal image. Matching "username=mori" as a plain
# substring is satisfied by "username=morilive"; matching "splash" anywhere is satisfied by
# `menu background splash.png` in stdmenu.cfg and by `nosplash` on the failsafe append line. Each
# of those is the same defect as reading the wrong PVD offset: the string is found, and it is not
# the thing being asserted.
opts=('boot=live' 'username=mori' 'hostname=mori' 'splash')
opt_re () { printf '(^|[[:space:]])%s([[:space:]]|$)' "$1"; }
iso_get /isolinux "$work/boot/isolinux"
isolinux_cfgs=("$work"/boot/isolinux/*.cfg)
if [[ -e ${isolinux_cfgs[0]:-} ]]; then
  for want in "${opts[@]}"; do
    hit=$(grep -lE "^[[:space:]]*append.*$(opt_re "$want")" "${isolinux_cfgs[@]}" 2>/dev/null \
          | xargs -r -n1 basename | tr '\n' ' ' || true)
    if [[ -n $hit ]]; then ok "isolinux carries $want (in $hit)"; else bad "no isolinux config carries $want"; fi
  done
  if grep -qi 'cutefish' "${isolinux_cfgs[@]}"; then
    bad "isolinux config names cutefish: $(grep -ril 'cutefish' "${isolinux_cfgs[@]}" | xargs -r -n1 basename | tr '\n' ' ')"
  else
    ok "isolinux config names no cutefish"
  fi
else
  bad "no isolinux configuration in the image, so it cannot boot in BIOS mode"
fi

# Whether the image boots with nobody at the machine. This was not a theoretical worry: the
# rehearsal image, built without Mori's bootloader config, sat at the live-build GRUB menu until
# a Return was sent over the QEMU monitor, because live-build's own
# /usr/share/live/build/bootloaders/grub-pc/config.cfg carries no timeout at all and GRUB then
# waits indefinitely. Mori ships config/bootloaders/grub-pc/config.cfg with `set timeout=1` and
# `timeout_style=hidden`, and that one file is what both the BIOS and the UEFI grub read -
# grub.cfg's first line is `source /boot/grub/config.cfg` - so if it is absent or has no timeout,
# an unattended validation boot stops here and the failure looks like a dead image.
if have /boot/grub/config.cfg; then
  iso_get /boot/grub/config.cfg "$work/boot/config.cfg"
  gtimeout=$(sed -n 's/^[[:space:]]*set[[:space:]]*timeout=//p' "$work/boot/config.cfg" 2>/dev/null | head -1 || true)
  if [[ $gtimeout =~ ^[0-9]+$ ]]; then
    ok "grub config.cfg sets timeout=$gtimeout, so the image boots unattended"
  elif [[ -n $gtimeout ]]; then
    bad "grub config.cfg sets timeout=$gtimeout, which is not an automatic boot"
  else
    bad "grub config.cfg sets no timeout: GRUB waits for a keypress"
  fi
else
  bad "no /boot/grub/config.cfg, so GRUB falls back to its default of waiting for input"
fi

if [[ -e ${isolinux_cfgs[0]:-} ]]; then
  itimeout=$(grep -h '^timeout' "${isolinux_cfgs[@]}" 2>/dev/null | head -1 | awk '{print $2}' || true)
  if [[ $itimeout =~ ^[0-9]+$ ]] && (( itimeout > 0 )); then
    ok "isolinux sets timeout $itimeout (tenths of a second), so BIOS boot is unattended"
  else
    bad "isolinux sets no usable timeout (reads '${itimeout:-none}')"
  fi
fi

for cfg in /boot/grub/grub.cfg /boot/grub/i386-pc/grub.cfg; do
  if have "$cfg"; then
    f="$work/boot/$(basename "$cfg")"
    iso_get "$cfg" "$f"
    if [[ -f $f ]]; then
      for want in "${opts[@]}"; do
        if grep -qE "^[[:space:]]*(linux|module)[[:space:]].*$(opt_re "$want")" "$f"; then
          ok "$(basename "$cfg") carries $want"
        else
          bad "$(basename "$cfg") does not carry $want"
        fi
      done
      if grep -qi 'cutefish' "$f"; then bad "$(basename "$cfg") names cutefish"; else ok "$(basename "$cfg") names no cutefish"; fi
    else
      bad "$cfg listed but could not be extracted"
    fi
  fi
done

echo
echo "== inside the squashfs =="
# No mount: unsquashfs reads the filesystem image directly. This is the part of the check that looks
# at what the installed system will contain, rather than at the container it is delivered in.
if [[ -n ${sq:-} ]]; then
  mkdir -p "$work/extract"
  root="$work/extract/$(basename "$sq")"
  iso_get "$sq" "$root"
  if [[ -f $root ]]; then
    ok "extracted $(basename "$root") ($(awk -v s="$(stat -c %s "$root")" 'BEGIN{printf "%.1f GiB", s/1024/1024/1024}'))"
    # unsquashfs prints every path under the extraction root it would use, so the listing is
    # normalised by removing that prefix: the names compared below are the names the installed
    # system has, which is what the checks are about. It goes in a file rather than staying in
    # a variable and being piped: `printf | grep -q` under pipefail is a race - grep stops at the
    # first match, printf is killed by SIGPIPE, and a path that is in the image is then reported
    # as missing.
    listing=$work/rootfs-listing.txt
    unsquashfs -no-progress -q -l "$root" 2>/dev/null | sed -e 's|^squashfs-root||' \
      | grep -v '^$' | sort > "$listing" || true
    for p in /usr/lib/os-release /usr/share/wayland-sessions/mori-wayland.desktop \
             /usr/bin/cutefish-compositor /usr/share/plymouth/themes/mori-bloom/mori-bloom.plymouth \
             /usr/share/icons/Cutefish/index.theme /var/lib/dpkg/status; do
      if grep -qxF "$p" "$listing"; then ok "rootfs has $p"; else bad "rootfs is missing $p"; fi
    done
    mkdir -p "$work/rootfs"
    unsquashfs -no-progress -q -f -d "$work/rootfs" "$root" \
      /usr/lib/os-release /usr/share/wayland-sessions/mori-wayland.desktop \
      /etc/os-release /var/lib/dpkg/status 2>/dev/null || true
    if [[ -f $work/rootfs/usr/lib/os-release ]]; then
      id=$(sed -n 's/^ID=//p' "$work/rootfs/usr/lib/os-release" || true)
      if [[ $id == mori ]]; then ok "/usr/lib/os-release ID=mori"; else bad "/usr/lib/os-release ID='$id'"; fi
      if grep -q '^NAME="Mori OS"' "$work/rootfs/usr/lib/os-release"; then
        ok "/usr/lib/os-release NAME=\"$(sed -n 's/^NAME=//p' "$work/rootfs/usr/lib/os-release" | tr -d '"')\""
      else
        bad "/usr/lib/os-release does not name Mori OS: $(head -2 "$work/rootfs/usr/lib/os-release" | tr '\n' ' ')"
      fi
    else
      bad "no /usr/lib/os-release extractable from the root filesystem"
    fi
    # The assertion the first image walked straight through. /usr/lib/os-release was already correct on
    # the superseded build; what a booted system actually reads is /etc/os-release, and on that build it
    # was a regular file saying `ID=debian`. So "the image's os-release says Mori" is only a statement
    # about the file the system opens - which is also why this resolves the link inside the extracted
    # tree rather than with `cat`, whose absolute link would leave the tree and read the host.
    etc_rel=$work/rootfs/etc/os-release
    if [[ -L $etc_rel ]]; then
      tgt=$(readlink "$etc_rel")
      case $tgt in
        *..*) bad "/etc/os-release -> $tgt: a relative link containing '..', not followed" ;;
        /*) resolved=$work/rootfs$tgt ;;
         *) resolved=$(dirname "$etc_rel")/$tgt ;;
      esac
      if [[ -e ${resolved:-/nonexistent} ]]; then
        eid=$(sed -n 's/^ID=//p' "$resolved" | tail -1)
        if [[ $eid == mori ]]; then
          ok "/etc/os-release -> $tgt, and that file is ID=mori"
        else
          bad "/etc/os-release -> $tgt, which says ID='$eid'"
        fi
      else
        bad "/etc/os-release -> $tgt, which is not in the image (dangling link)"
      fi
    elif [[ -f $etc_rel ]]; then
      eid=$(sed -n 's/^ID=//p' "$etc_rel" | tail -1)
      if [[ $eid == mori ]]; then
        ok "/etc/os-release is a regular file and says ID=mori"
      else
        bad "/etc/os-release is a regular file saying ID='$eid' - a Mori system reports as something else"
      fi
    else
      bad "/etc/os-release is not in the image at all"
    fi
    if [[ -f $work/rootfs/var/lib/dpkg/status ]]; then
      n=$(grep -c '^Package: ' "$work/rootfs/var/lib/dpkg/status" || true)
      # A live desktop image carries its own dpkg database, and that database is the honest package
      # manifest for the medium: not the list the build script hoped to install, but the list the
      # image will report once it is booted. A handful of entries means the chroot stage was never
      # populated, which a 3 GB squashfs on its own does not prove.
      if (( n >= 100 )); then
        ok "root filesystem carries a dpkg database of $n packages"
        awk '/^Package: /{p=$2} /^Version: /{v=$2} /^Architecture: /{a=$2} /^$/{if(p!=""){printf "%s\t%s\t%s\n",p,v,a; p=""} }' \
          "$work/rootfs/var/lib/dpkg/status" > "$work/package-manifest.tsv"
        ok "package manifest written to $work/package-manifest.tsv ($(wc -l < "$work/package-manifest.tsv") lines)"
        old=$(cut -f1 "$work/package-manifest.tsv" | grep -c '^cutefish-' || true)
        note "$old package names still begin with cutefish - wave 1 renames five binaries, and the rest of the desktop follows in later waves"
      else
        bad "the dpkg database holds only $n packages, so the image's root filesystem was not populated"
      fi
    else
      bad "no /var/lib/dpkg/status in the root filesystem - no package manifest can be read from the image"
    fi
  else
    bad "$sq could not be extracted from the image"
  fi
fi

echo
echo "== result: $pass passed, $fail failed =="
exit "$(( fail > 0 ? 1 : 0 ))"
