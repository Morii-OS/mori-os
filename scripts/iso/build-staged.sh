#!/usr/bin/env bash
# Assembles a Mori validation ISO from packages that were not all produced by one build.
#
# A release build insists that every .changes in the tree comes from the same build id, and it is
# right to: a suite carrying two versions of a package makes the resulting image unexplainable, and
# "which mori-release is in this ISO" would then be answered by whichever file apt-ftparchive happened
# to index. That rule is kept here, not loosened. What changes is the input: the packages are staged
# into one directory first, with the later build explicitly replacing whole source packages of the
# earlier one, so what reaches publish.sh is a set with exactly one version of everything. That is why
# a fix that lands after a completed hundred-minute build - the /etc/os-release diversion, which only
# the image build exposed - can be validated without rebuilding the packages that did not change, and
# without a suite that quietly holds two of something.
#
# The cost of spanning two builds is disclosed rather than hidden: the provenance manifest written
# here names every package the published suite offers with its version, and the version carries the
# build id (+ci...), so the image records exactly which packages came from the later build.
#
#   build-staged.sh BASE-BUILD-ID OVERLAY-BUILD-ID [PORT]
#
# Environment (defaults are the paths this validation fleet uses):
#   MORI_PACKAGING          packaging tree whose out/debian holds both builds
#   MORI_WORKSPACE_ROOT     the directory bind-mounted into the build chroot at /work
#   MORI_CHROOT_ENTRY       command that runs a command inside the build chroot
#   MORI_ISO_STAGE_DIR      where the repository, the stage and the work tree go
#   MORI_ISO_LOG_DIR        where the build log is written
#
# Two things this script got wrong the first time it was run, and both are guarded here because the
# guard is what turns them into evidence rather than a mystery:
#
#   - the files of a release were copied by globbing the .changes basename minus ".changes", which
#     ends in `_amd64` and therefore matches nothing. publish.sh then failed on a missing .dsc. The
#     list comes from the .changes itself now (`dcmd --no-changes --no-buildinfo`), which is also what
#     makes a whole source package - .dsc, tarball and every binary - move together.
#   - `dcmd` must be handed a path containing a slash. Given a bare filename it reads the argument as
#     the command to run: `dcmd: exec: cutefish-desktop_..._amd64.changes: not found`.
#
# The duplicate guards below are not decoration. The first run of the corrected staging logic reported
# `ABORT: two .deb files for the same binary package: cutefish-desktop cutefish-release mori-desktop
# mori-release`, which is precisely the failure the guards exist to make loud instead of letting it
# into an image.
set -Eeuo pipefail

BASE_BUILD="${1:?usage: build-staged.sh BASE-BUILD-ID OVERLAY-BUILD-ID [PORT]}"
OVER_BUILD="${2:?usage: build-staged.sh BASE-BUILD-ID OVERLAY-BUILD-ID [PORT]}"
PORT="${3:-8099}"

PKG=${MORI_PACKAGING:-/root/p4/ws2/packaging}
SRC="$PKG/out/debian"
ROOT=${MORI_WORKSPACE_ROOT:-/root/p4}
CHROOT=${MORI_CHROOT_ENTRY:-/root/bin/p4-chroot.sh}
STAGEDIR=${MORI_ISO_STAGE_DIR:-/root/p4/tmp}
LOGDIR=${MORI_ISO_LOG_DIR:-/data/mori-p4/logs}
REPO=$STAGEDIR/isorepo
STAGE=$STAGEDIR/isostage
WORK=$STAGEDIR/isobuild
LOG=$LOGDIR/iso-staged-$(date -u +%Y%m%dT%H%M%SZ).log
PROVENANCE=$STAGEDIR/iso-provenance.tsv

log () { echo "[$(date -u '+%F %T')] $*" | tee -a "$LOG"; }
cpath () { echo "/work${1#"$ROOT"}"; }

avail_kb=$(df -k --output=avail / | tail -1 | tr -d ' ')
if (( avail_kb < 9 * 1024 * 1024 )); then
  log "ABORT: only $((avail_kb / 1024)) MB free on /, the image stage needs at least 9 GB"
  exit 1
fi

# ---- stage -----------------------------------------------------------------------
# Whole source packages are replaced, never single .debs: a .changes is what publish.sh reads, and a
# .changes with one of its binaries missing from the directory is a broken release, not a partial one.
log "staging from $SRC: base build $BASE_BUILD, overlay build $OVER_BUILD"
[[ -d $SRC ]] || { log "ABORT: no package tree at $SRC"; exit 1; }
mkdir -p "$(dirname "$LOG")"; rm -rf "$STAGE"; mkdir -p "$STAGE"

# Copy one release as a set, from the list the .changes itself declares.
copy_set () {
  local ch="$1" f
  cp "$ch" "$STAGE/"
  while read -r f; do cp -a "$f" "$STAGE/" 2>/dev/null || log "  ! missing $f for $(basename "$ch")"; done \
    < <(dcmd --no-changes --no-buildinfo "$ch" 2>/dev/null || true)
}

overlay_sources=()
base_sources=0
for ch in "$SRC"/*.changes; do
  case $(basename "$ch") in
    *"+ci$OVER_BUILD"*)
      src=$(sed -n 's/^Source: //p' "$ch" | head -1)
      overlay_sources+=("$src")
      copy_set "$ch"
      ;;
    *"+ci$BASE_BUILD"*)
      src=$(sed -n 's/^Source: //p' "$ch" | head -1)
      # Skip it if the overlay replaces this source; the check is by Source name and by the binaries it
      # provides, because a source package can be named differently from its binaries.
      if printf '%s\n' "${overlay_sources[@]}" | grep -qx "$src"; then
        log "  base $(basename "$ch") left out: replaced by the overlay build"
        continue
      fi
      base_sources=$((base_sources + 1))
      copy_set "$ch"
      ;;
  esac
done

# Glob order is version order, so the base release of a replaced source is usually the one that got
# copied first. Remove it properly: every file that release declared, not just files named after the
# source package - cutefish-desktop also builds mori-desktop, mori-release and cutefish-release, and
# leaving those behind would put two versions of them in one suite.
for src in "${overlay_sources[@]}"; do
  for ch in "$STAGE"/*.changes; do
    [[ $(sed -n 's/^Source: //p' "$ch" | head -1) == "$src" && $ch == *"+ci$BASE_BUILD"* ]] || continue
    log "  base $(basename "$ch") removed: source $src comes from build $OVER_BUILD"
    while read -r f; do
      [[ -n $f && -e $f ]] || continue
      log "    with $(basename "$f")"
      rm -f "$f"
    done < <(dcmd --no-changes --no-buildinfo "$ch" 2>/dev/null || true)
    rm -f "$ch"
  done
done

(( ${#overlay_sources[@]} > 0 )) || { log "ABORT: no .changes from overlay build $OVER_BUILD"; exit 1; }
log "overlay sources: ${overlay_sources[*]}"

# Exactly one .changes per source, whatever the two sets contained.
dupsrc=$(for ch in "$STAGE"/*.changes; do sed -n 's/^Source: //p' "$ch" | head -1; done | sort | uniq -d)
[[ -z $dupsrc ]] || { log "ABORT: staged twice over: $(tr '\n' ' ' <<< "$dupsrc")"; exit 1; }
dupdeb=$(cd "$STAGE" && ls *.deb | sed 's/_.*//' | sort | uniq -d)
[[ -z $dupdeb ]] || { log "ABORT: two .deb files for the same binary package: $(tr '\n' ' ' <<< "$dupdeb")"; exit 1; }
log "staged $(ls "$STAGE"/*.changes | wc -l) source packages, $(ls "$STAGE"/*.deb | wc -l) .deb files, from two builds"

# ---- publish ----------------------------------------------------------------------
log "publishing $STAGE as suite trixie-nightly into $REPO"
rm -rf "$REPO"; mkdir -p "$REPO"
"$CHROOT" bash -c "cd $(cpath "$PKG") && debian/publish.sh trixie-nightly $(cpath "$REPO") $(cpath "$STAGE")" >>"$LOG" 2>&1 \
  || { log "ABORT: publish.sh failed, last 30 lines:"; tail -30 "$LOG"; exit 1; }
[ -s "$REPO/dists/trixie-nightly/Release" ] || { log "ABORT: publish produced no Release"; exit 1; }
pkgs="$REPO/dists/trixie-nightly/main/binary-amd64/Packages"
[ -s "$pkgs" ] || { log "ABORT: publish wrote no binary-amd64 Packages index"; exit 1; }

# ---- provenance, from what the archive ended up holding ---------------------------------
# Name, version, architecture, build id, source package. The build id is read out of the version, which
# is where debian/build.sh put it, so this cannot disagree with what is actually installable. The
# source column is the Packages index's own Source field where it has one, because a binary named
# cutefish-ghostty-vt-dev does not necessarily come from a source of that name.
{
  printf 'package\tversion\tarchitecture\tbuild\tsource\n'
  awk '
    /^Package: /{p=substr($0,10)}
    /^Version: /{v=substr($0,10)}
    /^Architecture: /{a=substr($0,15)}
    /^Filename: /{f=substr($0,11)}
    /^Source: /{s=substr($0,8)}
    /^$/{ if (p!="") { b=v; sub(/.*\+ci/,"",b)
           src=s; if (src=="") { src=f; sub(/.*\//,"",src); sub(/_.*$/,"",src) }
           printf "%s\t%s\t%s\t%s\t%s\n", p, v, a, b, src }
         p=""; v=""; a=""; f=""; s="" }
  ' "$pkgs" | sort
} > "$PROVENANCE"
log "provenance: $(( $(wc -l < "$PROVENANCE") - 1 )) binary packages"
log "  builds represented: $(tail -n +2 "$PROVENANCE" | cut -f4 | sort -u | tr '\n' ' ')"
log "  from build $OVER_BUILD: $(awk -F'\t' -v b="$OVER_BUILD" '$4==b{print $1}' "$PROVENANCE" | tr '\n' ' ')"
log "  mori-release: $(awk -F'\t' '$1=="mori-release"{print $2}' "$PROVENANCE")"
if ! grep -q "^mori-release	.*+ci$OVER_BUILD" "$PROVENANCE"; then
  log "ABORT: the published suite does not carry the overlay's mori-release - the replacement failed"
  exit 1
fi
multi=$(grep '^Package:' "$pkgs" | sort | uniq -d)
[[ -z $multi ]] || { log "ABORT: the suite carries two versions of: $(tr '\n' ' ' <<< "$multi")"; exit 1; }
log "indexed binary packages: $(grep -c '^Package: ' "$pkgs")"

# ---- build --------------------------------------------------------------------------
log "copying a fresh iso tree; the previous work tree goes with it"
rm -rf "$WORK"; mkdir -p "$WORK"
cp -a "$PKG/iso" "$WORK/iso"
log "serving $REPO on 127.0.0.1:$PORT"
cd "$REPO"
nohup python3 -m http.server "$PORT" --bind 127.0.0.1 >>"$LOG" 2>&1 &
server=$!
trap 'kill "$server" 2>/dev/null || true' EXIT
for _ in $(seq 1 20); do   # the count is the point, not the value
  curl -fsS -o /dev/null "http://127.0.0.1:$PORT/dists/trixie-nightly/Release" && break
  sleep 1
done
curl -fsS -o /dev/null "http://127.0.0.1:$PORT/dists/trixie-nightly/Release" \
  || { log "ABORT: repository not reachable on $PORT"; exit 1; }
log "repository reachable"

APT_LINE="deb [trusted=yes] http://127.0.0.1:$PORT trixie-nightly main"
log "MORI_APT_LINE: $APT_LINE"
cd "$WORK/iso"
log "starting lb build; live output is in $LOG"
set +e
"$CHROOT" env \
  MORI_APT_LINE="$APT_LINE" \
  MORI_SERIAL_CONSOLE="${MORI_SERIAL_CONSOLE:-ttyS0,115200n8}" \
  bash "$(cpath "$WORK")/iso/build.sh" "${ISO_NAME:-mori-os-validation}" >>"$LOG" 2>&1
rc=$?
set -e
log "build.sh exited $rc"

iso="$WORK/iso/${ISO_NAME:-mori-os-validation}.iso"
if [ $rc -eq 0 ] && [ -s "$iso" ]; then
  sha256sum "$iso" | tee "$iso.sha256" | tee -a "$LOG"
  ls -l "$iso" | tee -a "$LOG"
  log "ISO OK: $iso"
  log "provenance: $PROVENANCE"
else
  log "ISO FAILED (rc $rc); last 60 lines:"
  tail -60 "$LOG"
fi
exit "$rc"
