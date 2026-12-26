#!/usr/bin/env bash
# Says what a built .deb contains and what installing it would do to this
# machine, without installing it.
#
# Mori builds packages whose names are the ones the running desktop already has,
# so "it built" is not enough to know a package is safe. This answers three
# questions per package: where its files live, which of them some other installed
# package already owns, and which package it would displace.
#
#   scripts/check-deb-contents.sh                     # everything in out/debian
#   scripts/check-deb-contents.sh path/to/a.deb ...
#   scripts/check-deb-contents.sh --installable       # only the packages that
#                                                     # would add files rather
#                                                     # than replace one
#
# Exit status is 0 when nothing was found, 1 when a package writes outside /usr,
# shares a path with a different installed package, or would replace an
# installed package of its own name, and 2 on a bad invocation.
set -uo pipefail

DEBS=()
INSTALLABLE_ONLY=false
for arg in "$@"; do
  case "$arg" in
    --installable) INSTALLABLE_ONLY=true ;;
    -h|--help) sed -n '2,17p' "$0"; exit 0 ;;
    *) DEBS+=("$arg") ;;
  esac
done

if (( ${#DEBS[@]} == 0 )); then
  here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
  mapfile -t DEBS < <(find "$here/../mori-packaging/out/debian" -maxdepth 1 -name '*.deb' 2>/dev/null | sort)
fi
(( ${#DEBS[@]} > 0 )) || { echo "No .deb files to read." >&2; exit 2; }

# Every path an installed package owns, as "path<TAB>owner". Reading the dpkg
# lists directly is one pass over the disk; a dpkg -S per file would be one
# search per file.
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
OWNER="$TMP/owner"
while IFS= read -r list; do
  pkg="${list#/var/lib/dpkg/info/}"
  pkg="${pkg%%.*}"
  sed "s|^|$pkg\t|" "$list"
done < <(find /var/lib/dpkg/info -name '*.list' -readable) \
  | awk -F'\t' '{ print $2 "\t" $1 }' | grep -v -e '^/\t' -e '^\t' | sort -t$'\t' -k1,1 > "$OWNER"
wc -l < "$OWNER" | sed 's/^/Indexing /; s/$/ paths owned by installed packages/'

problems=0
reported=0
printf '\n%-34s %-7s %7s %8s %-24s %s\n' PACKAGE ARCH FILES OUTSIDE DISPLACES OWNED_ELSEWHERE
printf '%-34s %-7s %7s %8s %-24s %s\n' "-------" "----" "-----" "-------" "--------" "---------------"

for deb in "${DEBS[@]}"; do
  [[ -f "$deb" ]] || { echo "not a file: $deb" >&2; problems=$((problems + 1)); continue; }

  pkg="$(dpkg-deb -f "$deb" Package)"
  arch="$(dpkg-deb -f "$deb" Architecture)"
  dbgsym=false
  [[ "$pkg" == *-dbgsym ]] && dbgsym=true
  installed="$(dpkg-query -W -f='${Version}' "$pkg" 2>/dev/null)"

  if $INSTALLABLE_ONLY && { [[ -n "$installed" ]] || $dbgsym; }; then
    continue
  fi

  # The paths come out of the data archive rather than dpkg-deb -c, which puts a
  # link target where the name ends.
  paths="$TMP/paths"
  dpkg-deb --fsys-tarfile "$deb" | tar -t \
    | sed -e 's|^\./||' -e 's|/$||' | grep -v -e '^$' | sort -u > "$paths"
  count="$(wc -l < "$paths")"

  outside="$(sed -e 's|/[^/]*$||' "$paths" | cut -d/ -f1 | sort -u | grep -v -x usr | tr '\n' ' ')"
  collide="$(join -t$'\t' -1 1 -2 1 "$paths" "$OWNER" 2>/dev/null \
    | awk -F'\t' -v p="$pkg" '$3 != p { print $3 }' | sort | uniq -c | sort -rn \
    | awk '{ printf "%s(%s) ", $2, $1 }')"

  displaces="nothing"
  [[ -n "$installed" ]] && displaces="$pkg=$installed"

  printf '%-34s %-7s %7s %8s %-24s %s\n' "$pkg" "$arch" "$count" \
    "$(if [[ -n "$outside" ]]; then printf 'YES'; else printf 'no'; fi)" "$displaces" "${collide:-none}"

  reported=$((reported + 1))
  if [[ -n "$outside" ]]; then
    echo "    top-level directories used besides /usr: $outside"
    problems=$((problems + 1))
  fi
  if [[ -n "$collide" ]]; then
    echo "    paths another installed package owns: $collide"
    problems=$((problems + 1))
  fi
  if [[ -n "$installed" && "$dbgsym" == false ]]; then
    echo "    would replace the installed $pkg $installed; not for this machine"
    problems=$((problems + 1))
  fi
done

echo
echo "$reported package(s) reported, $problems finding(s)."
$INSTALLABLE_ONLY && echo "Filtered: packages already installed here, and -dbgsym packages, were left out."
exit $((problems > 0 ? 1 : 0))
