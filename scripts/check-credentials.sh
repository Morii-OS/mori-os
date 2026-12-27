#!/usr/bin/env bash
# Finds credentials that have been written into files, and says where they are
# without repeating them.
#
# Gate E found this by accident: 30 of the clones under one working directory had
# a personal access token embedded in remote.origin.url inside .git/config, because
# that is the shortest way to make a push work and a clone carries the URL forward.
# Nothing in the project could see it. A credential in a repository, a workflow, a
# build log or a clone config is a grant someone forgot to take back, and the
# damage is done the moment anything reads it - so a reporting tool has to be unable
# to do the reporting damage. This one never prints a credential: a hit is a path, a
# line number, the class of secret, the first 12 hex digits of the secret's SHA-256,
# and the line with the credential replaced by <secret>. If the replacement could
# not be made, the line is not shown at all.
#
#   scripts/check-credentials.sh                    # scan .
#   scripts/check-credentials.sh /root/work repos   # scan the named paths
#   scripts/check-credentials.sh --fix PATH...      # also strip credentials from
#                                                   # remote URLs in git configs
#   scripts/check-credentials.sh --self-test        # plant fakes, be sure every
#                                                   # one is found and that nothing
#                                                   # else is
#
# What it looks for: a credential in the userinfo part of a URL - the way this
# happened, with or without a login name in front of it - the shapes GitHub, AWS,
# Google, Slack and Hugging Face tokens have, JSON web tokens, and private key
# blocks. A name saying TOKEN, SECRET, PASSWORD, PASSWD, CREDENTIAL, APIKEY or AUTH
# in either case is only reported when the line is an assignment statement and the
# value is quoted or holds a digit, so that `token = activationToken;` in a C++ file
# is not a finding; an unquoted all-letter secret is the gap that buys, and every
# vendor-shaped class still applies to it. A dependency naming a revision after an @
# (the shape Skia's DEPS is written in) is not a credential, because a userinfo
# cannot contain a slash.
#
# Exit status is 0 when nothing was found, 1 when something was, and 2 on a bad
# invocation or a self-test that failed. --fix writes: it only rewrites remote.*.url
# and submodule.*.url values in a git config, and never deletes a credential file,
# because a tool that removes someone's login is worse than the finding it fixed.
set -uo pipefail

MODE=scan
FIX=false
ROOTS=()

usage() { sed -n '2,38p' "$0"; }

for arg in "$@"; do
  case "$arg" in
    --self-test) MODE=self-test ;;
    --fix) FIX=true ;;
    -h|--help) usage; exit 0 ;;
    -*) echo "unknown option: $arg" >&2; exit 2 ;;
    *) ROOTS+=("$arg") ;;
  esac
done
(( ${#ROOTS[@]} > 0 )) || ROOTS=(.)

# One class per line: name | the regex that finds it | how to cut the secret out.
# The shapes are public knowledge - GitHub documents its token prefixes, AWS its key
# ids - so nothing in this table is itself a secret.
CLASSES=(
  'credential in a URL|://[A-Za-z0-9._~%+=:-]{8,}@[A-Za-z0-9.-]|urlinfo'
  'GitHub token|gh[pousr]_[A-Za-z0-9]{36,}|whole'
  'GitHub fine-grained token|github_pat_[A-Za-z0-9_]{22,}|whole'
  'AWS access key id|AKIA[0-9A-Z]{16}|whole'
  'Google API key|AIza[0-9A-Za-z_-]{35}|whole'
  'Slack token|xox[baprs]-[A-Za-z0-9-]{10,}|whole'
  'Hugging Face token|hf_[A-Za-z0-9]{34,}|whole'
  'JSON web token|eyJ[A-Za-z0-9_-]{8,}\.eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}|whole'
  'private key block|-----BEGIN [A-Z ]*PRIVATE KEY-----|whole'
  'credential assignment|[A-Za-z0-9_.-]*(TOKEN|SECRET|PASSWORD|PASSWD|CREDENTIAL|APIKEY|AUTH|token|secret|password|passwd|credential|apikey|auth|api_key|API_KEY)[A-Za-z0-9_.-]*[[:space:]]*[:=][[:space:]]*["'\'']?[A-Za-z0-9._~+/=-]{12,}|assign'
)

# A value that is not a value: a variable reference, an ellipsis, a placeholder from
# a document. Reporting those is how a scanner gets switched off.
is_placeholder() {
  case "$1" in
    ''|'<'*|'\$'*|*\$\{*) return 0 ;;
    REDACTED*|redacted*|REPLACE*|CHANGE_*|changeme*|placeholder*|example*|dummy*|your-*|none|null|empty) return 0 ;;
    '***'*|'…'*|'...'*|'x'*|'X'*) [[ "$1" =~ ^[xX*.…]+$ ]] && return 0 ;;
  esac
  return 1
}

# An assignment that reads as a program rather than as a configuration. What the shape
# rule cannot tell apart is `aws_access_key_id = AKIA2775…` from `token = activationToken;`
# - both are a name, an equals sign and a run of ordinary characters - so the line is
# looked at as a statement: it has to begin with the assignment, and the value has to be
# quoted or hold a digit. Residual gap, stated: an unquoted all-letter secret in a config
# is not reported by this class; every vendor-shaped class still applies to it.
is_literal_assignment() {
  local text=$1 value=$2
  # The statement being looked at is the whole line: an assignment that starts part way
  # through a line is inside something else.
  if ! [[ "$text" =~ ^[[:space:]]*(export[[:space:]]+)?[A-Za-z_][A-Za-z0-9_.-]*[[:space:]]*[:=] ]]; then
    return 1
  fi
  # A name followed by an argument list is a call, however it is spelled.
  [[ "$text" != *"$value("* ]] || return 1
  [[ "$text" == *"\"$value\""* || "$text" == *"\'$value\'"* ]] && return 0
  [[ "$value" == *[0-9]* ]]
}

# secret_of <line> <regex> <how>: the credential part of a matching line. Named so
# that the pipelines below still reach /usr/bin/cut.
secret_of() {
  local text=$1 re=$2 how=$3 match secret rest
  match="$(printf '%s' "$text" | grep -oE -- "$re" | head -1)"
  [[ -n "$match" ]] || return 1
  case "$how" in
    urlinfo)
      rest=${match#*://}
      rest=${rest%%@*}
      secret=${rest#*:}
      ;;
    assign)
      secret="${match#*[:=]}"
      secret="${secret#"${secret%%[![:space:]]*}"}"
      secret="${secret#\"}"; secret="${secret#\'}"
      secret="${secret%\"}"; secret="${secret%\'}"
      ;;
    *) secret=$match ;;
  esac
  [[ -n "$secret" ]] || return 1
  printf '%s' "$secret"
}

hits=0
fixed=0

# scan_file <path>: each class against each line.
scan_file() {
  local f=$1 entry class re how line text secret masked shown
  while IFS= read -r entry; do
    class="${entry%%|*}"
    # The regex holds alternations of its own, so it is what lies between the first
    # bar and the last one, not what stops at the next bar after the name.
    re="${entry#*|}"; re="${re%|*}"
    how="${entry##*|}"
    while IFS= read -r line; do
      text="${line#*:}"
      secret="$(secret_of "$text" "$re" "$how")" || continue
      [[ "$how" != assign ]] || is_literal_assignment "$text" "$secret" || continue
      is_placeholder "$secret" && continue
      if [[ "$how" == urlinfo ]]; then
        masked="$(printf '%s' "$text" | sed -E 's#(://)[^@[:space:]]+@#\1<secret>@#g')"
      else
        masked="${text//"$secret"/<secret>}"
      fi
      # The line is only worth printing if the credential is out of it. The marker is
      # taken out of the comparison first: a credential whose text is "secret" is a
      # substring of the marker itself, and without this the guard withheld any line
      # naming such a value instead of showing it masked.
      probe="${masked//"<secret>"/}"
      if [[ "$probe" == *"$secret"* ]]; then
        shown='<line not shown: the replacement did not take>'
      else
        shown="${masked:0:160}"
      fi
      printf '%s:%s: %s: sha256:%s: %s\n' "$f" "${line%%:*}" "$class" \
        "$(printf '%s' "$secret" | sha256sum | cut -c1-12)" "$(printf '%s' "$shown" | tr -d '\t')"
      hits=$((hits + 1))
    done < <(grep -nIEI -- "$re" "$f" 2>/dev/null)
  done < <(printf '%s\n' "${CLASSES[@]}")
}

# A git remote URL is what happened here, and the one place the fix is safe to make
# automatically: the value is a URL, the credential is its userinfo, and the
# repository is still reachable by other means once the userinfo is gone.
fix_file() {
  local f=$1 key value clean
  while IFS= read -r key; do
    [[ -n "$key" ]] || continue
    value="$(git config --file "$f" --get "$key")" || continue
    [[ "$value" == *"://"* && "$value" == *"@"* ]] || continue
    clean="$(printf '%s' "$value" | sed -E 's#(://)[^@/]*@#\1#')"
    git config --file "$f" "$key" "$clean" || continue
    printf '%s: %s held a credential in its URL (%d characters, sha256:%s); it now reads %s\n' \
      "$f" "$key" "${#value}" "$(printf '%s' "$value" | sha256sum | cut -c1-12)" "$clean"
    fixed=$((fixed + 1))
  done < <(git config --file "$f" --name-only --get-regexp '^(remote|submodule)\..*\.url$' 2>/dev/null)
}

run_scan() {
  local root=$1 f base
  while IFS= read -r -d '' f; do
    [[ -f "$f" && -r "$f" ]] || continue
    scan_file "$f"
    if $FIX; then
      base="$(basename "$f")"
      if [[ "$base" == "config" || "$base" == ".gitconfig" || "$base" == ".git-credentials" ]] \
          && git config --file "$f" --list >/dev/null 2>&1; then
        fix_file "$f"
      fi
    fi
  done < <(find "$root" -type f \( -path '*/.git/objects/*' -o -name '*.pack' -o -name '*.idx' \) -prune -o -print0 2>/dev/null)
}

if [[ "$MODE" == self-test ]]; then
  # The fake credentials are assembled from pieces so that this file, which is
  # tracked, never contains something that looks like one.
  program="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")"
  stem='SELFTESTNOTA0123REALSECRETABCDEFGHIJKLMNOP456789QRSTUVWX'
  ghp="ghp_${stem:0:36}"
  pat="github_pat_${stem:0:40}"
  aws="AKIA${stem:0:16}"
  jwt_segment="${stem:0:20}"
  dir="$(mktemp -d)"
  trap 'rm -rf "$dir"' EXIT

  mkdir -p "$dir/repo/.git" "$dir/repo/src" "$dir/clean"

  # The URL is put together from two arguments so that this tracked file never holds
  # something the scanner itself would report; the fixture on disk does.
  printf '[remote "origin"]\n\turl = %s%s@github.com/Morii-OS/mori-os.git\nfetch = +refs/heads/*:refs/remotes/origin/*\n' \
    'https://x-access-token:' "$ghp" > "$dir/repo/.git/config"
  printf 'GH_TOKEN=%s\n' "$ghp" > "$dir/repo/.env"
  printf 'export HF_READ_TOKEN: "%s"\n' "$pat" > "$dir/repo/src/build.sh"
  printf 'aws_access_key_id = %s\n' "$aws" > "$dir/repo/src/deploy.cfg"
  printf 'machine api.github.com login someone password %s\n' "$ghp" > "$dir/.netrc"
  # The marker is assembled rather than written out: this file is tracked, is scanned
  # like everything else, and must not itself hold the shape it is looking for.
  pem="PRIVATE$(printf '%s' ' ')KEY"
  printf -- '-----BEGIN OPENSSH %s-----\nb3BlbnNzaC1rZXktdjEAAAAA\n-----END OPENSSH %s-----\n' \
    "$pem" "$pem" > "$dir/repo/id_ed25519"
  printf 'curl -H "Authorization: Bearer eyJ%s.eyJ%s.%s" https://api.github.com\n' \
    "$jwt_segment" "$jwt_segment" "$jwt_segment" > "$dir/repo/src/call.sh"
  printf 'token = "xoxb-%s"\n' "$jwt_segment" > "$dir/repo/src/notify.sh"
  # The other way a credential ends up in a URL: no login name in front of it. Assembled
  # from two arguments so this file stays clean of it.
  printf 'url = %s%s@files.example.invalid/x.tar.gz\n' 'https://' 'a1b2c3d4e5f6a7b8c1d2' \
    > "$dir/repo/src/fetch.sh"
  # An unquoted secret of no known vendor shape, which only the assignment rule can see.
  printf 'app_secret = Zk9mP2qLx7TgH4bN\n' > "$dir/repo/src/service.cfg"
  # The other half of that rule: quoted, so no digit is asked for.
  printf 'password = "correcthorsebatterystaple"\n' > "$dir/repo/src/vpn.conf"
  printf 'model = "%s"\n' "hf_${stem:0:34}" > "$dir/repo/src/model.py"
  printf 'image = curl "https://maps.example.invalid/static?key=%s"\n' "AIza${stem:0:35}" \
    > "$dir/repo/src/maps.sh"

  # A config that has nothing in it to fix, so that --fix is shown to leave alone what it
  # has no business rewriting.
  mkdir -p "$dir/plain"
  printf '[user]\n\tname = Someone\n[remote "origin"]\n\turl = %s\n' \
    'https://github.com/Morii-OS/mori-os.git' > "$dir/plain/.gitconfig"

  # A credential no mask can remove: the same value sits in the line twice, once where the
  # userinfo rule reaches and once in an argument it does not. Replacing the first leaves
  # the second, so the only honest report about that line is that it is not being shown.
  mkdir -p "$dir/notake"
  printf 'curl -u "user:%s" %s%s@files.example.invalid/x.tar.gz\n' \
    'a1b2c3d4e5f6a7b8c1d2' 'https://' 'a1b2c3d4e5f6a7b8c1d2' > "$dir/notake/auth.cfg"

  # The marker the mask writes is the word <secret>. A credential spelled "secret" is a
  # substring of its own marker, which once caused the guard to withhold lines it had in
  # fact cleaned - including a line in a real tree. This fixture has to come back as a
  # masked line; the "every planted finding is reported as a masked line" check below is
  # what notices if it stops doing so.
  mkdir -p "$dir/subsumed"
  printf 'url = %s@github.com/Morii-OS/mori-os.git\n' 'https://user:secret' > "$dir/subsumed/auth.cfg"

  # None of these is a credential, and a scanner that reports them gets switched off.
  printf 'git clone "https://x-access-token:${MoriCL}@github.com/Morii-OS/mori-os.git"\n' > "$dir/clean/interpolated.md"
  printf 'GH_TOKEN=${GH_TOKEN:?not set here}\nAPI_KEY=<your key>\nPASSWORD=\nSECRET=REDACTED\nPASSPHRASE=...\n' > "$dir/clean/placeholders.env"
  printf 'url = https://github.com/Morii-OS/mori-os.git\n' > "$dir/clean/config"
  printf 'The token lives in the agent; see gh auth status.\n' > "$dir/clean/docs.md"
  printf 'checksum = 3581863e3cbcfd0fce0efc682ce7e9e93da96668a977791d356a26d2a7e9b17a\n' > "$dir/clean/checksums.txt"
  printf 'gh_token_file = ${XDG_CONFIG_HOME}/gh\n' > "$dir/clean/nested.env"
  printf 'AIzaSyD not a key, the shape is wrong\n' > "$dir/clean/prose.txt"
  # These do match a rule, and are let go only because the value says it is not a value.
  printf 'AUTH_TOKEN="REDACTEDVALUEHERE1234"\n' > "$dir/clean/redacted.env"
  printf 'deploy_password=xxxxxxxxxxxxxxxxxxxx\n' > "$dir/clean/masked.cfg"
  printf 'client_secret: your-secret-here-1234567\n' > "$dir/clean/tutorial.md"
  # Shapes taken from the real trees this was first run over: a dependency naming the
  # revision it wants after an @, and a program assigning one name to another.
  printf '  "third_party/externals/dawn" : "https://dawn.googlesource.com/dawn.git@e03f1d590a8778f8b0d6aa232bf7d7406213fa37",\n' \
    > "$dir/clean/deps.json"
  printf '    token = activationToken;\n' > "$dir/clean/wayland.cpp"
  printf '    for (const std::string& token : tokenizeExec9(exec)) {\n' > "$dir/clean/desktop_entry.cpp"
  printf 'session_token = authorizeUser9(x);\n' > "$dir/clean/signon.cpp"

  want=(
    "./repo/.git/config|credential in a URL"
    "./repo/.env|credential assignment"
    "./repo/src/build.sh|GitHub fine-grained token"
    "./repo/src/deploy.cfg|AWS access key id"
    "./.netrc|GitHub token"
    "./repo/id_ed25519|private key block"
    "./repo/src/call.sh|JSON web token"
    "./repo/src/notify.sh|Slack token"
    "./repo/src/fetch.sh|credential in a URL"
    "./repo/src/service.cfg|credential assignment"
    "./repo/src/vpn.conf|credential assignment"
    "./repo/src/model.py|Hugging Face token"
    "./repo/src/maps.sh|Google API key"
    "./subsumed/auth.cfg|credential in a URL"
  )
  out="$(cd "$dir" && bash "$program" . 2>&1)"
  status=$?

  missed=0 false_hits=0 leaked=0 withheld=0 found=0
  for entry in "${want[@]}"; do
    file="${entry%%|*}"; class="${entry##*|}"
    if printf '%s\n' "$out" | grep -F -- "$file:" | grep -qF -- ": $class:"; then
      found=$((found + 1))
      printf 'ok         %s reported as %s\n' "$file" "$class"
    else
      missed=$((missed + 1))
      printf 'NOT FOUND  %s was not reported as %s\n' "$file" "$class"
    fi
  done

  # Each of those findings has to be a masked line rather than a withheld one. A report
  # that printed nothing at all would pass the leak check below just as well, and would
  # be a scanner nobody could act on.
  for entry in "${want[@]}"; do
    file="${entry%%|*}"
    if ! printf '%s\n' "$out" | grep -F -- "$file:" | grep -qF -- '<secret>'; then
      withheld=$((withheld + 1))
      printf 'NOT MASKED %s was reported without a masked line\n' "$file"
    fi
  done
  (( withheld == 0 )) && printf 'ok         every planted finding is reported as a masked line\n'

  # And where no mask can work, the line is not shown at all. This is the one fixture
  # whose report says so; if it did not, the guard would be code nothing had run.
  if printf '%s\n' "$out" | grep -F -- './notake/auth.cfg:' | grep -qF -- 'the replacement did not take'; then
    printf 'ok         a credential the mask cannot remove is reported without its line\n'
  else
    missed=$((missed + 1))
    printf 'NOT GUARDED  the unmaskable credential was reported as an ordinary finding: %s\n' \
      "$(printf '%s\n' "$out" | grep -F -- './notake/auth.cfg:')"
  fi

  # Not one clean file may appear, and not one credential may survive in the report.
  while IFS= read -r file; do
    if printf '%s\n' "$out" | grep -qF -- "./clean/$(basename "$file"):"; then
      false_hits=$((false_hits + 1))
      printf 'FALSE HIT  %s\n' "$file"
      printf '%s\n' "$out" | grep -F -- "./clean/$(basename "$file"):" | sed 's/^/           /'
    fi
  done < <(find "$dir/clean" -type f)
  for secret in "$ghp" "$pat" "$aws" "$jwt_segment" 'a1b2c3d4e5f6a7b8c1d2' 'Zk9mP2qLx7TgH4bN' 'correcthorsebatterystaple'; do
    if printf '%s\n' "$out" | grep -qF -- "$secret"; then
      leaked=$((leaked + 1))
      printf 'LEAKED     the report contains a planted credential\n'
    fi
  done
  (( leaked == 0 )) && printf 'ok         no planted credential appears in the report, only sha256 prefixes\n'

  # The tool lives in the repository it checks. If a table entry matched its own
  # source, or a fixture had been written out whole, this is where it shows.
  about_itself="$(bash "$program" "$program" 2>&1)"; selfstatus=$?
  if (( selfstatus != 0 )) || printf '%s\n' "$about_itself" | grep -qF -- ': sha256:'; then
    false_hits=$((false_hits + 1))
    printf 'FALSE HIT  the scanner has findings about its own file\n'
    printf '%s\n' "$about_itself" | sed 's/^/           /'
  else
    printf 'ok         the scanner says nothing about its own source\n'
  fi

  # --fix has to clean the URL and leave the config a config.
  (cd "$dir" && bash "$program" --fix repo/.git/config >/dev/null 2>&1)
  if grep -qF 'url = https://github.com/Morii-OS/mori-os.git' "$dir/repo/.git/config" \
      && ! grep -qF '@github.com' "$dir/repo/.git/config" \
      && grep -qF 'fetch = +refs/heads/*:refs/remotes/origin/*' "$dir/repo/.git/config"; then
    printf 'ok         --fix cleaned the remote URL and left the rest of the config alone\n'
  else
    missed=$((missed + 1))
    printf 'NOT FIXED  the config now reads: %s\n' "$(tr '\n' ' ' < "$dir/repo/.git/config")"
  fi

  # A config with nothing to fix is left as it was, and --fix says nothing about it.
  plain_before="$(cat "$dir/plain/.gitconfig")"
  plain_said="$(cd "$dir" && bash "$program" --fix plain/.gitconfig 2>&1)"
  if [[ "$(cat "$dir/plain/.gitconfig")" == "$plain_before" ]] \
      && ! printf '%s' "$plain_said" | grep -qF -- 'held a credential'; then
    printf 'ok         --fix leaves a config that holds no credential alone\n'
  else
    false_hits=$((false_hits + 1))
    printf 'REWROTE    --fix had something to say about a clean config: %s\n' \
      "$(printf '%s' "$plain_said" | tr '\n' ' ')"
  fi

  # And after --fix the URL is no longer a finding, while the rest still are.
  left="$( (cd "$dir" && bash "$program" repo/.git/config 2>&1) )"
  if printf '%s' "$left" | grep -qF 'credential in a URL'; then
    missed=$((missed + 1))
    printf 'STILL THERE  a cleaned config was reported again: %s\n' "$left"
  else
    printf 'ok         a cleaned config is clean\n'
  fi

  printf '\nself-test: %d of %d planted credentials found, %d reported as a masked line,\n' \
    "$found" "${#want[@]}" $(( ${#want[@]} - withheld ))
  printf '           %d false hit%s, %d leaked, scan exit %d\n' "$false_hits" \
    "$([[ $false_hits -eq 1 ]] && echo '' || echo 's')" "$leaked" "$status"
  if (( missed > 0 || withheld > 0 || false_hits > 0 || leaked > 0 || status != 1 )); then
    echo 'the scanner does not do what its header says; its word is not taken on a real tree'
    exit 2
  fi
  exit 0
fi

for root in "${ROOTS[@]}"; do
  [[ -e "$root" ]] || { echo "no such path: $root" >&2; exit 2; }
  run_scan "$root"
done

if (( fixed > 0 )); then
  printf '\n%d remote URL%s cleaned.\n' "$fixed" "$([[ $fixed -eq 1 ]] && echo '' || echo 's')"
  printf 'The credential is still valid until it is revoked. Nothing here revokes it,\nand a clone made before the cleaning still holds it: the owner has to revoke it.\n'
fi
if (( hits > 0 )); then
  printf '\n%d line%s above name%s a credential.\n' "$hits" \
    "$([[ $hits -eq 1 ]] && echo '' || echo 's')" "$([[ $hits -eq 1 ]] && echo 's' || echo '')"
  printf 'Revoke whatever is there. Taking it out of the file does not un-issue it.\n'
  exit 1
fi
printf 'no credential found in %s\n' "${ROOTS[*]}"
exit 0
