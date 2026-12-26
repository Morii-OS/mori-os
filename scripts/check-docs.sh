#!/usr/bin/env bash
# Checks the documentation that ships in this repository.
#
# The website these files fed was published by another project, from a different
# repository, on a trigger that can never fire here. Nothing checked the files
# themselves. What CI can decide:
#
#   * a relative link or image points at a file that exists;
#   * a #anchor names a heading that exists in the file the link points to;
#   * the documents that introduce Mori's own product do not name Cutefish in
#     their first line, which is where a reader learns what they are reading.
#
# Heading structure is reported but does not fail the run: several of these
# documents are sectioned working reports with more than one level-one heading
# on purpose, and a check nobody intends to satisfy is deleted rather than
# fixed. Pass --strict-headings to make it one.
#
# Technical names are exempt from everything and stay: repository names, package
# names, org.cutefish.* D-Bus services, cutefish_* Wayland interfaces, .pot
# files, upstream URLs. Attribution is not a defect.
#
# Usage: scripts/check-docs.sh [--strict-headings] [path ...]
set -Eeuo pipefail

cd "$(git rev-parse --show-toplevel)"

strict_headings=false
if [[ "${1:-}" == "--strict-headings" ]]; then
  strict_headings=true
  shift
fi

if [[ $# -gt 0 ]]; then
  files=("$@")
else
  # The phase logs and the handoff documents quote upstream text deliberately;
  # checking their prose would only teach people to skip the job.
  mapfile -t files < <(git ls-files '*.md' \
    | grep -v -E '^(PHASE[0-9A-Z]*-ACTION-LOG|CLOUD-(PROMPT|HANDOFF))')
fi

problems=0
notices=0

anchors_of() {
  # GitHub's anchor for a heading: lowercased, backticks and emphasis dropped,
  # anything that is not a letter, digit, space, hyphen or underscore removed,
  # then every remaining space becomes a hyphen. The removal is done before the
  # replacement and not collapsed, because "C - the" keeps both spaces and
  # therefore yields a double hyphen - the mistake here is easy to make and turns
  # a working link into a reported failure.
  grep -o '^#\+ .*' "$1" | sed 's/^#\+ //; s/[`*]//g' \
    | tr 'A-Z' 'a-z' | sed 's/[^a-z0-9 _-]//g; s/^ *//; s/ *$//; s/ /-/g' | sort -u
}

for file in "${files[@]}"; do
  [[ -f "$file" ]] || { echo "FAIL $file: listed but not present"; problems=$((problems + 1)); continue; }
  dir="$(dirname "$file")"

  h1=$(grep -c '^# ' "$file" || true)
  if [[ "$h1" -ne 1 ]]; then
    echo "note $file: $h1 level-one headings"
    notices=$((notices + 1))
    if [[ "$strict_headings" == true ]]; then
      problems=$((problems + 1))
    fi
  fi

  own_anchors=$(anchors_of "$file")
  while IFS= read -r link; do
    [[ -n "$link" ]] || continue
    case "$link" in
      http://*|https://*|mailto:*|data:*|\#*) ;;
      *) [[ -e "$dir/${link%%#*}" ]] \
           || { echo "FAIL $file: ${link%%#*} does not exist"; problems=$((problems + 1)); } ;;
    esac
    [[ "$link" == *\#* ]] || continue
    anchor="${link#*\#}"
    target="${link%%#*}"
    if [[ -z "$target" ]]; then
      grep -qxF "$anchor" <<<"$own_anchors" \
        || { echo "FAIL $file: no heading for #$anchor in this file"; problems=$((problems + 1)); }
    elif [[ "$target" == *.md && -f "$dir/$target" ]]; then
      grep -qxF "$anchor" <(anchors_of "$dir/$target") \
        || { echo "FAIL $file: no heading for #$anchor in $target"; problems=$((problems + 1)); }
    fi
  done < <(grep -o '](\([^)]*\))' "$file" | sed 's/^](//; s/)$//' | sort -u)

  case "$file" in
    docs/*|CONTRIBUTING.md|PROJECT_VISION.md|README.md)
      # A document that is deliberately somebody else's - upstream's build
      # guide, kept because it documents the components - says so with
      #   <!-- identity: upstream -->
      # on its first line, so the exemption is written in the file a reader
      # opens rather than in a list somewhere else that goes stale.
      if grep -q '^<!-- identity: upstream -->' "$file"; then
        continue
      fi
      first=$(grep -m1 -v '^[[:space:]]*$' "$file" | sed 's/^#\+ //')
      if grep -qiw Cutefish <<<"$first" && ! grep -qi "upstream\|derived\|built on\|Cutefish OS project" <<<"$first"; then
        echo "FAIL $file: opens by naming Cutefish as the product: \"$first\""
        problems=$((problems + 1))
      fi
      ;;
  esac
done

if ((problems)); then
  echo "$problems problem(s) and $notices structural note(s) in ${#files[@]} documents." >&2
  exit 1
fi
echo "ok: ${#files[@]} documents, links and anchors resolve ($notices structural note(s))"
