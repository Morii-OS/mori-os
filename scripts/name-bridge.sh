#!/usr/bin/env bash
# Optional compatibility symlinks from the upstream project names to the renamed
# Mori checkouts in this workspace.
#
# debian/build.sh no longer needs this: it resolves directories through
# mori-packaging/project-map. The links exist for anything else that still
# assumes an upstream name is a directory beside mori-packaging, such as an old
# script, a manual `cd cutefish-toolkit`, or a build step copied from upstream
# documentation.
#
# The pairing is read from mori-packaging/project-map so it is written down once.
#
#   name-bridge.sh            create the missing links
#   name-bridge.sh --check    report without changing anything
#   name-bridge.sh --remove   delete only the links this script would make
set -uo pipefail

WS="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
MAP="${MORI_PROJECT_MAP:-$WS/mori-packaging/project-map}"
MODE=create

case "${1:-}" in
  --check)  MODE=check ;;
  --remove) MODE=remove ;;
  "")       ;;
  *) echo "Usage: $0 [--check|--remove]" >&2; exit 2 ;;
esac

if [[ ! -f "$MAP" ]]; then
  echo "Error: $MAP not found." >&2
  echo "       This bridge only exists to mirror that file; clone mori-packaging first," >&2
  echo "       or point MORI_PROJECT_MAP at a map of the same shape." >&2
  exit 2
fi

# "versions entry  checkout directory", comments ignored.
declare -a UP=() MORI=()
while read -r project dir _; do
  [[ -z "$project" || "$project" == \#* ]] && continue
  UP+=("$project")
  MORI+=("$dir")
done < "$MAP"

if (( ${#UP[@]} == 0 )); then
  echo "Error: $MAP contains no mappings." >&2
  exit 2
fi
echo "Reading ${#UP[@]} mappings from ${MAP#"$WS/"}"
echo

rc=0
for ((i = 0; i < ${#UP[@]}; i++)); do
  up="${UP[i]}"
  mori="${MORI[i]}"
  target="$WS/$mori"
  link="$WS/$up"

  if [[ "$MODE" == remove ]]; then
    if [[ -L "$link" && "$(readlink "$link")" == "$mori" ]]; then
      rm "$link" && echo "removed  $up"
    fi
    continue
  fi

  if [[ ! -d "$target" ]]; then
    echo "skip     $up -> $mori (no such checkout)"
    rc=1
    continue
  fi

  if [[ -L "$link" ]]; then
    [[ "$(readlink "$link")" == "$mori" ]] && { echo "ok       $up -> $mori"; continue; }
    echo "conflict $up is a symlink to $(readlink "$link"); left alone"
    rc=1
    continue
  fi

  if [[ -e "$link" ]]; then
    echo "conflict $up already exists and is not a symlink; left alone"
    rc=1
    continue
  fi

  if [[ "$MODE" == check ]]; then
    echo "missing  $up -> $mori"
    rc=1
    continue
  fi

  ln -s "$mori" "$up" && echo "created  $up -> $mori"
done

if [[ "$MODE" == remove ]]; then
  echo "Bridge removed. The Mori checkouts are untouched."
  exit 0
fi

if [[ "$MODE" == create ]]; then
  echo
  for ((i = 0; i < ${#UP[@]}; i++)); do
    up="${UP[i]}"
    [[ -e "$WS/$up" ]] || continue
    head=$(git -C "$WS/$up" rev-parse --short HEAD 2>/dev/null) || { echo "unusable $up: not a Git checkout"; rc=1; continue; }
    echo "resolves $up at $head"
  done
fi

exit "$rc"
