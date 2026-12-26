#!/usr/bin/env bash
# Runs a script inside a booted guest over the serial console, and brings the result back.
#
# What this host has is a machine it can boot but cannot show: no /dev/kvm, no display, one
# serial port. boot-iso.sh with SERIAL=socket puts that serial on a unix socket held by
# serial-drive.py, which logs every byte and turns lines written to a fifo into keystrokes
# on the guest's ttyS0 getty. That is a two-way console, so a script can be typed in.
#
# The way back is virtio-9p: boot-iso.sh shares $LOGDIR with the guest under the mount tag
# `morishare` with security_model=none, so a file the guest writes into the share appears on
# the host in the same directory. Everything a run produces therefore lands in a real file
# instead of having to be read back out of a terminal transcript. The transcript is kept as
# the human-readable evidence; the file is what the reports are measured from.
#
#   NAME=mori-live LOGDIR=/data/mori-p4/vm guest-run.sh GUEST_SCRIPT [SECONDS]
#
# Environment:
#   LOGIN_USER   console user to log in as          (default mori)
#   LOGIN_PASS   password, or a file holding it     (default /etc/mori-vm-pass)
#   SHARE_TAG    9p mount tag                       (default morishare)
#   MOUNT_POINT  where the guest mounts it          (default /mnt/share)
#   SKIP_MOUNT=1 do not mount: used by the self-test against a fake guest
#   SEND_TIMEOUT seconds one line may wait for console backpressure (default 360)
#   LOGIN_SHELL_WAIT seconds a shell may take to appear after the login password (default 120)
#   GUEST_ENV   shell assignments to carry to the guest run, one per line, through the share rather
#               than typed - a host environment variable does not reach the guest at all. Never put a
#               secret in it: the staged file is world-readable in the share.
#
# The password never appears on a host command line, and never has to appear in the transcript:
# it is typed at a prompt - getty's, or sudo's - where the tty has echo switched off. The live
# image's own credential comes from Debian live-config, which writes the documented live default
# unless the build overrides it; /etc/mori-vm-pass holds whatever this validation fleet uses.
#
# Exit codes: 0 the guest script ran and its output came back, 1 no root console shell or no
# completion marker inside the window, 2 usage or missing pieces. A guest script that itself
# failed still exits 0 here, because a journey that failed is a finding about the operating
# system and must not be reported as a failure of this harness.
set -Eeuo pipefail

script=${1:?usage: guest-run.sh GUEST_SCRIPT [SECONDS]}
seconds=${2:-600}
name=${NAME:-mori-boot}
out=${LOGDIR:-/data/mori-p4/vm}
login_user=${LOGIN_USER:-mori}
login_pass=${LOGIN_PASS:-/etc/mori-vm-pass}
share_tag=${SHARE_TAG:-morishare}
mount_point=${MOUNT_POINT:-/mnt/share}

log=$out/$name-serial.log
fifo=$out/$name-serial.in
run_id=$(date -u +%Y%m%dT%H%M%SZ)-$$
host_out=$out/$name-$run_id.out
guest_out=$mount_point/$name-$run_id.out

for path in "$log" "$fifo"; do
  [[ -e $path ]] || { echo "missing $path - is $name booting with SERIAL=socket?" >&2; exit 2; }
done
[[ -r $script ]] || { echo "cannot read guest script: $script" >&2; exit 2; }

if [[ -f $login_pass ]]; then
  password=$(head -1 "$login_pass" | tr -d '\r\n')
  password_from="file $login_pass"
else
  password=$login_pass
  password_from="LOGIN_PASS"
fi
[[ -n $password ]] || { echo "no console password: set LOGIN_PASS or write it to $login_pass" >&2; exit 2; }

sent=0
# A write to the input pipe blocks in open() when nothing is reading it, so an unbounded send
# would hang here forever with the guest already gone - the self-test caught exactly that, and
# hung rather than passing. Every line is therefore typed with a deadline, and a line that is not
# accepted ends the run instead of the session.
#
# The deadline has to outlast the driver's own backpressure wait, not just an idle pipe. When the
# guest is slower than this script, serial-drive.py deliberately stops reading the fifo until the
# console has taken what it already has, and a 20-second watchdog then turned a slow guest into a
# harness abort - which is how a validation run ended mid-script with the driver still alive.
# SEND_TIMEOUT is the budget for one line; SERIAL_DRIVE_SEND_WAIT in the driver is its side of the
# same agreement, and a line that clears neither is a console that has really stopped.
send_timeout=${SEND_TIMEOUT:-360}
send() { type_line "$1" 0; }
# A run that was interrupted while typing a script leaves the shell *inside* the here-document it
# started: the prompt is `>`, and every line the next run sends is swallowed as heredoc body instead of
# being run. That is what happened on the installed system after a typed transfer was refused on its
# checksum - the following run's `sudo` line went into a `tee` and the console never answered. Ctrl-C
# ends whatever read is in progress, and the empty line after it is for a shell still waiting on a
# quoted string; both are harmless on a clean prompt, which is the state this is normally run against.
interrupt_console() { type_line $'\003' 0; sleep 1; type_line '' 0; }
# The transcript records whatever the tty echoes back; what is kept out of it is this script's own
# echo of the secret, so a paste of the host log does not carry the credential twice over.
send_secret() { type_line "$password" 1; }
type_line() {
  local text=$1 secret=$2
  # The offset is taken before the line is written, not after. A guest that answers in the same
  # millisecond would otherwise land its reply before a later mark and be excluded from the very
  # search that waits for it, which is how a working login was read as "no password prompt".
  send_mark=$(wc -c < "$log")
  if ! timeout "$send_timeout" sh -c 'printf "%s\n" "$1" > "$2"' _ "$text" "$fifo"; then
    # Two different faults, and the old message named only one of them. Whether the driver process
    # is still alive is the difference between "the console is dead" and "this harness gave up", so
    # it is asked rather than assumed.
    driver_pid=$(cat "$out/$name-serial.pid" 2>/dev/null || echo "")
    if [[ -n $driver_pid ]] && kill -0 "$driver_pid" 2>/dev/null; then
      echo "!! the guest took no console input for ${send_timeout}s: the serial driver ($driver_pid)" \
           "is running but the port is not draining, so the guest has stopped reading its console" >&2
    else
      echo "!! nothing is reading $fifo: the serial driver for $name is gone, so the console is dead" >&2
    fi
    exit 1
  fi
  sent=$((sent + 1))
  if [[ $secret == 1 ]]; then
    echo "   [$sent] <password from $password_from, typed at a prompt with echo off>"
  else
    echo "   [$sent] $text"
  fi
}
if [[ -f $out/$name-serial.pid ]] && ! kill -0 "$(cat "$out/$name-serial.pid")" 2>/dev/null; then
  echo "!! the serial driver recorded for $name has exited; nothing is carrying the console" >&2
  exit 2
fi

# Every wait starts from the bytes the previous command had produced, not from the whole file: a
# marker left in the transcript by an earlier attempt must not satisfy a later check, or a run that
# failed twice would be reported as a success on the strength of an old line. Three scopes:
#   send (default) - from where the last typed line was typed, which is what a reply to it needs
#   new            - from now, for a reply expected only after some event that is not a keystroke
#   all            - the whole log, for the first prompt, which may have been printed long before
send_mark=0
expect() { # fixed string, matched by bash rather than by grep, so no pattern characters to escape
  local pattern=$1 timeout=${2:-60} scope=${3:-send} mark=0 waited=0 chunk
  [[ $scope == new ]] && mark=$(wc -c < "$log")
  [[ $scope == all ]] && mark=0
  [[ $scope == send ]] && mark=$send_mark
  while (( waited < timeout )); do
    chunk=$(tail -c +"$((mark + 1))" "$log" 2>/dev/null | tr -d '\r')
    [[ $chunk == *"$pattern"* ]] && return 0
    sleep 1
    waited=$((waited + 1))
  done
  return 1
}

# A regex rather than a string, because a marker whose value is a number has to be waited for by
# its value: the text typed at the console - `echo MORI_EXIT_$?` - contains `MORI_EXIT_`, so a
# plain substring check would be satisfied by the echo of the command and report a run finished
# before it started. `MORI_EXIT_[0-9]+` cannot match anything the terminal echoes back.
expect_re() {
  local pattern=$1 timeout=${2:-60} scope=${3:-whole} mark=0 rc waited=0
  [[ $scope == new ]] && mark=$(wc -c < "$log")
  # Without this line a `send` scope silently searched the whole transcript, which is the one scope
  # the reused-console probe below needs: the answer to the line just typed, and nothing older.
  [[ $scope == send ]] && mark=$send_mark
  while (( waited < timeout )); do
    # Not `grep -q`. A -q grep leaves the pipe as soon as it has its match, which makes the `tail`
    # feeding it die of SIGPIPE, and under `set -o pipefail` the pipeline then reports non-zero: a
    # marker that is plainly in the transcript reads as absent. Two real runs ended this way on a
    # 117 KB log whose answer had already arrived - "the guest never answered the mount attempt",
    # while the log said MORI_MOUNTED_25. `grep -c` consumes everything it is given, so nothing is
    # cut short, and the count it prints is the answer.
    matched=$(tail -c +"$((mark + 1))" "$log" 2>/dev/null | tr -d '\r' | grep -cE -- "$pattern" || true)
    [[ ${matched:-0} -gt 0 ]] && return 0
    sleep 1
    waited=$((waited + 1))
  done
  return 1
}

# A typed line echoes back from the tty before the shell runs it, so a probe whose reply is the
# same text as the command proves nothing. `$(whoami)` and `$(id -u)` are expanded only by the
# shell, so MORI_SHELL_mori and MORI_ROOT_0 can only be output.
probe_user() { send 'echo MORI_SHELL_$(whoami)'; expect 'MORI_SHELL_'"$login_user" "${1:-15}"; }

# One probe line is not enough straight after a password. The getty still owns the tty while the login
# finishes, so the characters typed at it are split between two readers: on the installed system the
# getty took `echo MORI_SHELL_$(whoami` and the new bash took the trailing `)`, which answered with
# "syntax error near unexpected token `)'" and no marker, and a 120s wait on an answer that could never
# arrive was read as a refused login on a machine that had in fact logged in. Each attempt is therefore
# a fresh line, and an interrupted one is cleared before the next is typed.
probe_for_shell() {
  local waited=0 budget=${LOGIN_SHELL_WAIT:-120} step=${LOGIN_PROBE_STEP:-20}
  while (( waited < budget )); do
    send 'echo MORI_SHELL_$(whoami)'
    expect 'MORI_SHELL_'"$login_user" "$step" && return 0
    interrupt_console
    waited=$((waited + step + 2))
  done
  return 1
}

# What is on the console *now* is asked before anything is assumed, in a form both answers can be
# read from: a line containing `$(whoami)_$(id -u)`. A shell expands it and prints a name and a
# number; a getty echoes the typed characters back unchanged, so the reply still holds `$(` and the
# pattern cannot match anything but output. This exists because a second run against the same boot
# inherits the first run's shell *and* its transcript, and a search for `login:` over the whole log is
# satisfied by the prompt the earlier session answered twenty minutes ago: the real host typed a
# username into a live root shell, read "-bash: mori: command not found", and reported a login failure
# for a console that had answered every command.
#
# The cost is one failed login on a console that is a getty - the probe line is read as a username -
# which is why it is paid once, here, and the login path below never probes blind again: after this the
# harness knows which of the two it is talking to.
console_uid=
ask_console() {
  send 'echo MORI_SHELL_$(whoami)_$(id -u)'
  expect_re 'MORI_SHELL_[a-z]+_[0-9]+' "${1:-10}" send || return 1
  # The answer is read back and not merely matched: which shell is sitting on this console decides
  # whether the escalation below still has to happen. `tail -1` takes this run's reply, because the
  # search is over the transcript up to the point the probe was sent.
  console_uid=$(tr -d '\r' < "$log" | grep -oE 'MORI_SHELL_[a-z]+_[0-9]+' | tail -1 | sed 's/.*_//')
  return 0
}

# A root shell for the rest of the run, so no later journey needs sudo and no later line needs
# the password. sudo asks on the tty with echo off, which is why the credential stays out of the
# transcript; a build with NOPASSWD skips the prompt branch and still ends at the marker.
become_root() {
  send "sudo -p 'MORI_SUDOPW ' -i"
  if expect 'MORI_SUDOPW' 15; then send_secret; fi
  # The same split-tty hazard as the login probe, and slower besides: on the installed system a root
  # shell appears only after PAM, the user's environment and - while the display manager is starting a
  # session in the background - several tens of seconds of emulated CPU. One 30s wait on one typed line
  # was measured as too short, so the answer is asked for repeatedly inside a budget.
  local waited=0 budget=${ROOT_SHELL_WAIT:-150} step=${ROOT_SHELL_STEP:-25}
  while (( waited < budget )); do
    # The prompt can arrive late enough to miss the check above, and a password prompt is the one thing
    # a retry loop must not type past.
    if expect 'MORI_SUDOPW' 3; then send_secret; fi
    send 'echo MORI_ROOT_$(id -u)'
    expect 'MORI_ROOT_0' "$step" && { echo "   the console is a root shell now"; return 0; }
    interrupt_console
    waited=$((waited + step + 2))
  done
  echo "!! no root shell within ${budget}s of the sudo call" >&2
  return 1
}

login() {
  local attempt=1
  if ask_console "${SHELL_WAIT:-10}"; then
    echo "   console already holds a shell from an earlier run (uid ${console_uid:-unknown}); no login attempted"
    # Returning straight out of here was the bug: the caller then printed "root console shell is
    # live" about a shell that belonged to an ordinary user. On the live image every earlier run had
    # already escalated, so the shortcut was never wrong until it was; on the installed system the
    # previous run had logged in as mori and stopped before sudo, so an entire journey script was
    # typed into an unprivileged shell - `mkdir: cannot create directory '/mnt/share': Permission
    # denied`, a share that looked empty, and a script transfer that fell back to typing 529 lines.
    # A reused console skips the *login*, nothing else.
    if [[ ${SKIP_ROOT:-0} == 1 || ${console_uid:-} == 0 ]]; then return 0; fi
    become_root || return 1
    return 0
  fi
  # A getty. Whatever prompt its failed login left behind is answered with an empty line, and the
  # prompt waited for is one printed *after* that - never one already in the transcript.
  send ' '
  while (( attempt <= ${LOGIN_ATTEMPTS:-3} )); do
    expect 'login:' "${LOGIN_WAIT:-60}" send && break
    send ' '
    attempt=$((attempt + 1))
  done
  (( attempt <= ${LOGIN_ATTEMPTS:-3} )) || { echo "!! no login prompt on the console within the window" >&2; return 1; }
  attempt=1
  while (( attempt <= ${LOGIN_ATTEMPTS:-3} )); do
    send "$login_user"
    if expect 'Password:' 25; then
      send_secret
    elif probe_user 5; then
      break                      # an image whose console needs no password
    else
      echo "!! the console asked for neither a password nor a shell" >&2
      return 1
    fi
    # The window after the password is the slowest one on an emulated machine, and it is not a fixed
    # cost: the first login on the installed system took 48s from the password to the shell prompt
    # (pam_systemd, the user's systemd instance, the MOTD scripts) where the live image answers in a
    # few seconds. 30s there was measured as too short, and the harness gave up on a console that had
    # in fact logged in - it then found no new `login:` prompt, because there was none to find, and
    # reported "the console stopped offering a prompt" for a machine that was sitting at a shell.
    probe_for_shell && break
    echo "   console refused login attempt $attempt" >&2
    attempt=$((attempt + 1))
    expect 'login:' 30 send || { echo "!! the console stopped offering a prompt" >&2; return 1; }
  done
  [[ ${SKIP_ROOT:-0} == 1 ]] && return 0
  become_root
}

echo "== guest-run $run_id on $name, console $log"
interrupt_console
if ! login; then
  echo "!! no root console shell within the window; last 25 transcript lines:" >&2
  tr -d '\r' < "$log" | tail -25 >&2
  exit 1
fi
echo "   root console shell is live"

# Two console habits have to be removed before anything is typed, both found by running this
# against a guest rather than by reading the manual: history expansion is on in an interactive
# shell, and the lines below contain != and exclamation marks, so one expansion mistake would
# silently alter a journey; and bash 5.1 switches on bracketed paste for a terminal it believes
# can take it, whose escape markups then arrive inside a heredoc body as ^[[?2004l and are handed
# to the shell as a command. The bind is quiet because a build without readline support has no
# such variable to set, and that must not look like a failed login.
send 'set +H; bind "set enable-bracketed-paste off" 2>/dev/null; export PS1="mori-console# "; echo MORI_READY$(id -u)'
expect_re 'MORI_READY[0-9]+' 20 || true

if [[ ${SKIP_MOUNT:-0} != 1 ]]; then
  send "mkdir -p $mount_point; mountpoint -q $mount_point || mount -t 9p -o trans=virtio,version=9p2000.L $share_tag $mount_point"
  send 'echo MORI_MOUNTED_$(ls '$mount_point' | wc -l)'
  # Three minutes, not one. A TCG guest with no hardware virtualisation answers a `mount -t 9p` in
  # well over a minute when it is still doing anything else, and the mount line did arrive here -
  # ~5 seconds after a 60-second window had already given up and ended the run.
  expect_re 'MORI_MOUNTED_[0-9]+' "${MOUNT_WAIT:-180}" || { echo "!! the guest never answered the mount attempt" >&2; exit 1; }
fi

# The script travels as a heredoc so it does not depend on the share that this run mounts - but the
# share is preferred when it is up, for two reasons found by running this against a real guest. The
# first is throughput: 425 lines typed at a TCG serial console is the slowest part of a run. The
# second is integrity, which matters more. A heredoc body that the console drops, delays or
# interleaves still leaves a non-empty file, and `test -s` called that a good copy. So the guest is
# now asked for the checksum of what it actually received, and a script that arrived differently from
# the one on the host ends the run instead of producing a result.
want_md5=$(md5sum "$script" | awk '{print $1}')
staged=$out/$name-$run_id.sh
delivered=no
if [[ ${SKIP_MOUNT:-0} != 1 ]] && cp "$script" "$staged" 2>/dev/null; then
  send "cp $mount_point/${name}-${run_id}.sh /tmp/$run_id.sh"
  send 'echo MORI_COPY_$(md5sum < /tmp/'"$run_id"'.sh 2>/dev/null | cut -c1-32)'
  # scope=send: the typed line itself contains `MORI_COPY_$(`, which cannot match 32 hex characters,
  # and an earlier run's MORI_COPY answer must not satisfy this one.
  if expect "MORI_COPY_$want_md5" "${COPY_WAIT:-120}" send; then delivered=share; fi
fi
if [[ $delivered == no ]]; then
  if [[ ${SKIP_MOUNT:-0} != 1 ]]; then echo "   the share could not carry the script, typing it instead"; fi
  send "tee /tmp/$run_id.sh > /dev/null << 'MORI_RUN_EOF'"
  while IFS= read -r line || [[ -n $line ]]; do send "$line"; done < "$script"
  send "MORI_RUN_EOF"
  send 'echo MORI_COPY_$(md5sum < /tmp/'"$run_id"'.sh 2>/dev/null | cut -c1-32)'
  if expect "MORI_COPY_$want_md5" "${COPY_WAIT:-180}" send; then delivered=typed; fi
fi
if [[ $delivered == no ]]; then
  got=$(tr -d '\r' < "$log" | grep -oE 'MORI_COPY_[0-9a-f]{32}' | tail -1 || true)
  echo "!! the guest script did not arrive intact: host md5 $want_md5, guest reported ${got:-nothing}" >&2
  echo "   refusing to run a script that may be truncated or reordered - a journey measured on the" \
       "wrong file is a finding about the harness, not about the operating system" >&2
  exit 1
fi
if [[ -f $staged ]]; then rm -f "$staged"; fi
echo "   guest script arrived intact over the $delivered path"

# GUEST_ENV carries shell assignments to the guest run, one per line, the same way the script itself is
# carried: through the share, never typed. It exists because an environment variable set on the host
# does not reach the guest at all - the first run of inspect-installed.sh was launched with
# WRITE_CONSOLE=1 in the host environment, the guest saw nothing, and the script then reported in its
# own honest words that "WRITE_CONSOLE=0: nothing was changed on the disk". A harness option that is
# silently ignored is worse than one that is missing, because the log looks like a decision was made.
#
# The assignments are sourced inside a subshell so a reused console does not carry them into the next
# run: an export that leaks is how one journey's settings end up in another's results.
# Nothing secret goes in here - the file is world-readable in the share, and the transcript keeps the
# path. Secrets stay in files the guest reads itself, which is what install-in-guest.sh's PASSWORD_FILE
# does.
run_cmd="bash /tmp/$run_id.sh > $guest_out 2>&1"
env_staged=""
if [[ -n ${GUEST_ENV:-} ]]; then
  if [[ $delivered != share ]]; then
    echo "!! GUEST_ENV was set but the script arrived by typing, so the environment could not be carried" >&2
    echo "   refusing to run a configured script whose configuration did not arrive" >&2
    exit 1
  fi
  env_staged=$out/$name-$run_id.env
  printf '%s\n' "$GUEST_ENV" > "$env_staged"
  send "cp $mount_point/${name}-${run_id}.env /tmp/$run_id.env"
  run_cmd="( set -a; . /tmp/$run_id.env; bash /tmp/$run_id.sh > $guest_out 2>&1 )"
  echo "   guest environment carried: $(printf '%s\n' "$GUEST_ENV" | cut -d= -f1 | tr '\n' ' ')"
fi

send "$run_cmd; echo MORI_EXIT_\$(echo \$?)"
# scope=send, not a search of the whole transcript. A reused console carries the `MORI_EXIT_0` of the
# run before this one, and a completion check satisfied by that reports the run finished while the
# guest was still in its first seconds - it collected a seven-line fragment of a probe that had not
# yet reached its third section, and called that the result.
if ! expect_re 'MORI_EXIT_[0-9]+' "$seconds" send; then
  echo "!! no exit marker within ${seconds}s; the run is still going, or the console died" >&2
  exit 1
fi
code=$(tr -d '\r' < "$log" | grep -oE 'MORI_EXIT_[0-9]+' | tail -1)
# The marker is printed by the shell before the write to the share has necessarily reached the
# host, so the file is waited for rather than tested once; a check that races its own transport
# reports a missing artifact on a run that in fact produced it.
for _ in $(seq 1 30); do [[ -f $host_out ]] && break; sleep 1; done
[[ -f $host_out ]] || { echo "!! no output came back over the share: $host_out"; exit 1; }
if [[ -n $env_staged ]]; then rm -f "$env_staged"; fi
echo "== $code, output: $host_out ($(wc -l < "$host_out") lines)"
exit 0
