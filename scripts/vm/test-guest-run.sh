#!/usr/bin/env bash
# Proves guest-run.sh against a fake guest, before any of it is trusted on a real boot.
#
# guest-run.sh drives a machine over a serial console and reads the result back through a
# shared directory. Both ends are easy to get wrong in a way that looks like success: a tty
# echoes what it is typed, so a naive "wait for the marker" passes on the echo of the command
# rather than on its output, and a harness that reports "the run finished" while the file it
# claims to have collected does not exist would hand a fabricated journey result straight into
# the validation report.
#
# So the fake guest answers with a real shell: forkpty, bash on the slave, bytes copied between
# the pty and the socket, exactly the shape QEMU's serial chardev plus getty makes. Three runs:
#
#   real  a guest that asks for a user and a password, then runs a script  -> must exit 0 and
#         the script's own text must arrive back on the host side
#   echo  a guest that only echoes what it is sent                        -> must exit 1, which
#         is what shows the markers are matched against output and not against the tty echo
#   dead  a console with no login prompt at all                           -> must exit 1
#
#   test-guest-run.sh [WORKDIR]
set -Eeuo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
work=${1:-/tmp/mori-guest-run-selftest}
rm -rf "$work"; mkdir -p "$work"
printf 'live\n' > "$work/pass"

cat > "$work/guest.py" <<'PYEOF'
"""A fake serial console. Two modes, both answering as a socket server the way QEMU does."""
import os, pty, select, socket, sys, time

sock_path, mode = sys.argv[1], sys.argv[2]
user, password = sys.argv[3], sys.argv[4]

if os.path.exists(sock_path):
    os.unlink(sock_path)
srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
srv.bind(sock_path)
srv.listen(1)

client, _ = srv.accept()
client.setblocking(False)

_buf = bytearray()

def take_until_cr(timeout=60):
    """One console line: serial-drive.py terminates every line with CR, as a terminal does.

    The buffer is kept between calls, so two lines that arrive in one read are two lines and not one
    line plus a lost second; and a wait that times out returns None rather than an empty line, because
    a getty that has been given nothing has not been given a wrong username. Returning "" there made a
    quiet console look like a string of failed logins, and the fake guest hung up on a harness that was
    simply taking its time - the shape of the bug this whole file exists to catch.
    """
    end = time.time() + timeout
    while time.time() < end:
        if b"\r" in _buf:
            line = bytes(_buf[: _buf.index(b"\r")])
            del _buf[: _buf.index(b"\r") + 1]
            return line.decode("utf-8", "replace")
        try:
            ready, _, _ = select.select([client], [], [], 0.2)
        except (OSError, ValueError):
            return None
        if not ready:
            continue
        try:
            data = client.recv(4096)
        except BlockingIOError:
            continue
        if not data:
            return None
        _buf.extend(data)
    return None

if mode == "silent":
    # A console that answers nothing: the 8250 is there, the socket is connected, and no prompt
    # ever arrives. The harness must give up rather than report a login it never got.
    time.sleep(600)
    sys.exit(0)

if mode in ("shell", "shelluser"):
    # A console a previous run left logged in. The transcript already carries a `login:` line from
    # that session, so a harness that searches the whole log for the prompt is satisfied by text the
    # guest printed before this run started, types a username into a live shell, and reports a login
    # failure for a console that has been answering every line. The banner below is deliberately the
    # same shape the real boot produced; the difference from `real` is that no getty is waiting.
    client.sendall(b"\nDebian GNU/Linux 13 MoriSelfTest 13 MoriSelfTest ttyS0\nMoriSelfTest login: \nLinux MoriSelfTest 6.0.0 #1 SMP\nLast login: now on ttyS0\nMORI_EXIT_7\n")
    pid, master = pty.fork()
    if pid == 0:
        os.execvpe("/bin/bash", ["bash", "--noprofile", "--norc", "-i"],
                   {"HOME": "/root", "PATH": os.environ["PATH"], "TERM": "linux", "PS1": " MoriSelfTest # "})
    open_sockets = [client, master]
    while open_sockets:
        try:
            ready, _, _ = select.select(open_sockets, [], [], 1.0)
        except (OSError, ValueError):
            break
        for source in list(ready):
            try:
                data = source.recv(4096) if source is client else os.read(source, 4096)
            except (BlockingIOError, OSError):
                continue
            if not data:
                if source in open_sockets:
                    open_sockets.remove(source)
                continue
            target = master if source is client else client
            try:
                if target is master:
                    os.write(target, data.replace(b"\r", b"\n"))
                else:
                    target.sendall(data)
            except OSError:
                if source in open_sockets:
                    open_sockets.remove(source)
    sys.exit(0)

if mode == "echo":
    # The failure mode this exists to rule out: a console that offers a login prompt and hands
    # every typed character straight back. A harness satisfied by that is a harness that proves
    # nothing, because the echo of `echo MORI_SHELL_$(whoami)` is not a shell answering.
    client.sendall(b"\nDebian GNU/Linux 13 MoriSelfTest 13 MoriSelfTest ttyS0\nMoriSelfTest login: ")
    while True:
        try:
            ready, _, _ = select.select([client], [], [], 1.0)
        except (OSError, ValueError):
            break
        if not ready:
            continue
        try:
            data = client.recv(4096)
        except BlockingIOError:
            continue
        if not data:
            break
        client.sendall(data)
    sys.exit(0)

client.sendall(b"\nDebian GNU/Linux 13 MoriSelfTest 13 MoriSelfTest ttyS0\nMoriSelfTest login: ")
# A serial getty keeps offering the prompt; it is not a website with a lockout. Three was an
# accident of the first draft and turned a slow harness into a closed console.
for attempt in range(8):
    name = take_until_cr()
    if name is None:
        sys.exit(0)
    if name.strip() != user:
        client.sendall(b"\nLogin incorrect\nMoriSelfTest login: ")
        continue
    client.sendall(b"\nPassword: ")
    got = take_until_cr()
    if got is None or got != password:
        client.sendall(b"\nLogin incorrect\nMoriSelfTest login: ")
        continue
    break
else:
    sys.exit(0)

client.sendall(b"\nLinux MoriSelfTest 6.0.0 #1 SMP\nLast login: now on ttyS0\n")

# A console that loses a line of a long typed script - the fault the host cannot see by looking at the
# file the guest ends up with, because a truncated heredoc is still a non-empty file, so `test -s`
# called that a good copy and a journey measured on a script that had quietly lost a section was
# reported as a finding about the operating system. `corrupt` mode forwards every CR-terminated line
# except the one carrying MORI_DROP_LINE, which is precisely what the checksum check must catch.
_partial = bytearray()

def to_master(data):
    if mode != "corrupt":
        return data.replace(b"\r", b"\n")
    _partial.extend(data)
    parts = _partial.split(b"\r")
    del _partial[:]
    _partial.extend(parts[-1])              # an incomplete line is delayed, never dropped
    return b"".join(part + b"\n" for part in parts[:-1] if b"MORI_DROP_LINE" not in part)

env = {"HOME": "/root", "PATH": os.environ["PATH"], "TERM": "linux", "PS1": " MoriSelfTest # "}
pid, master = pty.fork()
if pid == 0:
    os.execvpe("/bin/bash", ["bash", "--noprofile", "--norc", "-i"], env)

# A console line arrives terminated by CR and bash reads LF; the reverse direction needs no
# translation, which is why the transcript shows the \r characters a terminal produces.
open_sockets = [client, master]
while open_sockets:
    try:
        ready, _, _ = select.select(open_sockets, [], [], 1.0)
    except (OSError, ValueError):
        break
    if not ready:
        continue
    for source in list(ready):
        try:
            data = source.recv(4096) if source is client else os.read(source, 4096)
        except (BlockingIOError, OSError):
            continue
        if not data:
            open_sockets.remove(source)
            continue
        target = master if source is client else client
        try:
            if target is master:
                os.write(target, to_master(data))
            else:
                target.sendall(data)
        except OSError:
            open_sockets.remove(source)
PYEOF

# The script under test: it must run as root on the fake guest, write its findings to the share,
# and the text below has to turn up on the host side for the run to count.
cat > "$work/journey.sh" <<'JEOF'
#!/usr/bin/env bash
echo "JOURNEY_RAN uid=$(id -u) user=$(whoami)"
echo "JOURNEY_ENV=${MORI_TEST_MARKER:-absent}"
echo "JOURNEY_HOSTNAME=$(hostname)"
# MORI_DROP_LINE: a comment whose only purpose is to be the line the corrupt console loses.
echo "JOURNEY_END"
JEOF

pass=0; fail=0; skip=0
check() { # name expected_rc actual_rc evidence(only required when 0 is expected)
  local name=$1 want=$2 got=$3 evidence=${4:-}
  if [[ $got == "$want" ]] && { [[ $want != 0 ]] || [[ -n $evidence ]]; }; then
    echo "ok   $name (exit $got)"; pass=$((pass + 1))
  else
    echo "FAIL $name: wanted exit $want, got $got; evidence: ${evidence:-none}"; fail=$((fail + 1))
  fi
}

# SKIP_ROOT is left to the caller so this one function can also drive the sudo branch.
run_case() { # mode name [skip_root] [skip_mount] [seed_megabytes] -> sets case_rc, case_out
  local mode=$1 name=$2 skip_root=${3:-1} skip_mount=${4:-1} seed=${5:-0}
  local serial=$work/$name-serial.log sock=$work/$name-serial.sock in=$work/$name-serial.in
  rm -f "$sock" "$in"; mkfifo "$in"; : > "$serial"
  # A transcript an earlier run had already filled, with the marker this harness waits for near the
  # front of it - the shape that made the completion check report an answer as missing. A `grep -q`
  # leaves the pipe as soon as it has matched, the `tail` feeding it is killed writing the rest, and
  # under `set -o pipefail` that killed tail becomes the pipeline's exit status: the marker is found
  # and the wait says it was not. Two real runs ended this way with MORI_MOUNTED_25 in the log.
  if (( seed > 0 )); then
    # Not `yes ... | head`: this script runs under `set -o pipefail`, so the SIGPIPE that `head`
    # always leaves behind would abort the suite with status 141 - which is what the first version of
    # this case did, failing the run it was there to test.
    python3 -c 'import sys; sys.stdout.write("MORI_MOUNTED_1\n" + ("x" * 70 + "\n") * 30000)' > "$serial"
  fi
  PATH="${EXTRA_PATH:+$EXTRA_PATH:}$PATH" python3 "$work/guest.py" "$sock" "$mode" root live > "$work/$name-guest.log" 2>&1 &
  local guest=$!
  python3 "$here/serial-drive.py" "$sock" "$serial" "$in" > "$work/$name-driver.log" 2>&1 &
  local driver=$!
  # The driver waits for the guest to listen, so give the server a moment before the client starts.
  for _ in 1 2 3 4 5 6 7 8 9 10; do [[ -S $sock ]] && break; sleep 0.5; done
  NAME=$name LOGDIR=$work LOGIN_USER=${CASE_LOGIN_USER:-root} LOGIN_PASS=$work/pass MOUNT_POINT=$work \
    GUEST_ENV="${GUEST_ENV:-}" \
    SKIP_MOUNT=$skip_mount SKIP_ROOT=$skip_root LOGIN_WAIT=${LOGIN_WAIT:-10} LOGIN_ATTEMPTS=2 \
    timeout 420 bash "${RUNNER:-$here/guest-run.sh}" "$work/journey.sh" 120 > "$work/$name-run.log" 2>&1 \
    && case_rc=0 || case_rc=$?
  kill "$guest" "$driver" 2>/dev/null || true
  wait "$guest" "$driver" 2>/dev/null || true
  case_out=$(ls -1 "$work/$name-"*.out 2>/dev/null | head -1 || true)
}

echo "== guest-run.sh self-test in $work"

run_case real real
check "real guest logs in and returns its output" 0 "$case_rc" \
  "$(grep -l JOURNEY_RAN "$case_out" 2>/dev/null)"
if [[ -n ${case_out:-} ]]; then
  if grep -q 'JOURNEY_RAN uid=0 user=root' "$case_out"; then
    echo "ok   the script ran as root on the guest"; pass=$((pass + 1))
  else
    echo "FAIL the returned output does not say who ran it"; fail=$((fail + 1))
  fi
  if grep -q 'JOURNEY_END' "$case_out"; then
    echo "ok   the whole script reached the guest, heredoc and all"; pass=$((pass + 1))
  else
    echo "FAIL the script arrived cut short"; fail=$((fail + 1))
  fi
fi
# A password is never written into the transcript by this harness's own echo, only by the tty.
if grep -q 'typed at a prompt with echo off' "$work/real-run.log"; then
  echo "ok   the credential was typed at a prompt, not printed by the harness"; pass=$((pass + 1))
else
  echo "FAIL the harness did not take the redacted path for the password"; fail=$((fail + 1))
fi

# The sudo branch, taken for real: the fake guest's shell here is a live bash, and `sudo -i` is
# the operating system's own sudo. On this host that command does not ask for a password, which is
# exactly the branch where a harness that waited for a prompt would sit and wait forever.
run_case real sudoed 0
check "the sudo branch reaches a root shell" 0 "$case_rc" "$(grep -l JOURNEY_RAN "$case_out" 2>/dev/null)"
if [[ -f $work/sudoed-serial.log ]] && grep -qF 'MORI_ROOT_$(id -u)' "$work/sudoed-serial.log"; then
  echo "ok   the root probe was typed, and its answer is what the check above matched on"; pass=$((pass + 1))
else
  echo "FAIL the sudo case never reached a shell to type the probe into"; fail=$((fail + 1))
fi

# The console a second run finds already open. Both halves are required: the run has to succeed, and
# it must succeed without typing a username into the shell that was already sitting there - the real
# host produced "-bash: mori: command not found" for exactly that, and a harness that only checked the
# exit status would not have distinguished the reused console from a fresh login.
run_case shell reused
check "a console an earlier run left open is reused" 0 "$case_rc" \
  "$(grep -l JOURNEY_RAN "$case_out" 2>/dev/null)"
if grep -q 'already holds a shell' "$work/reused-run.log"; then
  echo "ok   the reused console was reported as reused, not as a login"; pass=$((pass + 1))
else
  echo "FAIL the reused console took the login path anyway"; fail=$((fail + 1))
fi
if grep -qF 'command not found' "$work/reused-serial.log"; then
  echo "FAIL a username was typed into the live shell: $(grep -F -m1 'command not found' "$work/reused-serial.log")"; fail=$((fail + 1))
else
  echo "ok   nothing was typed into the shell as if it were a login prompt"; pass=$((pass + 1))
fi
# The reused console's transcript also carries a `MORI_EXIT_7` from the session before it, so this run
# is the test for the completion check as well: reporting the stale 7 would mean the harness stopped
# waiting the moment it typed the command and collected whatever fragment the share happened to hold.
if grep -q '== MORI_EXIT_0,' "$work/reused-run.log"; then
  echo "ok   the run waited for this run's exit marker, not the previous run's"; pass=$((pass + 1))
else
  echo "FAIL the completion marker was matched against old transcript text: $(grep -o 'MORI_EXIT_[0-9]*' "$work/reused-run.log" | tail -1)"; fail=$((fail + 1))
fi
if [[ -n ${case_out:-} ]] && grep -q JOURNEY_END "$case_out"; then
  echo "ok   the collected output is a finished run, not a fragment"; pass=$((pass + 1))
else
  echo "FAIL the collected output was cut short"; fail=$((fail + 1))
fi

# The two-megabyte transcript, with its marker near the front. A harness that reports "the guest
# never answered" about an answer already in its own log is worse than one that times out, because
# the message points at the guest; two real runs were ended by this while MORI_MOUNTED_25 sat in the
# file. The mount branch is the one that searches from the start of the transcript, so it is opened
# here for real (SKIP_MOUNT=0) instead of being skipped as it is in the cases above. The fake guest's
# `mount -t 9p` fails on the host, which is the point: the harness must decide from the transcript.
run_case real longlog 1 0 1
check "a marker near the front of a two-megabyte transcript is found" 0 "$case_rc" \
  "$(grep -l JOURNEY_RAN "$case_out" 2>/dev/null)"
if grep -q 'never answered the mount attempt' "$work/longlog-run.log"; then
  echo "FAIL the mount answer was missed in a large transcript"; fail=$((fail + 1))
else
  echo "ok   the large transcript was searched to the end, not cut short by a found marker"; pass=$((pass + 1))
fi
if [[ -f $work/longlog-serial.log ]] && (( $(wc -c < "$work/longlog-serial.log") > 1500000 )); then
  echo "ok   the transcript really was large: $(wc -c < "$work/longlog-serial.log") bytes"; pass=$((pass + 1))
else
  echo "FAIL the longlog case ran against a small transcript, so it tested nothing"; fail=$((fail + 1))
fi

run_case echo echoguest
check "an echoing guest is not mistaken for a shell" 1 "$case_rc" ""
if [[ -f $work/echoguest-serial.log ]] && grep -qF 'MORI_SHELL_$(whoami)_$(id -u)' "$work/echoguest-serial.log" \
   && ! grep -qE 'MORI_SHELL_[a-z]+_[0-9]+' "$work/echoguest-serial.log"; then
  echo "ok   the echo control returned the probe unchanged, with no expanded name and uid to match on"; pass=$((pass + 1))
else
  echo "FAIL the echo control never received the probe, or answered it like a shell would"; fail=$((fail + 1))
fi

run_case silent silentguest
check "a silent console fails, and says so" 1 "$case_rc" ""

# ------------------------------------------------- a console that loses a line of the typed script
# The integrity check on the script transfer is only worth having if a real loss is caught. `corrupt`
# mode forwards every line the host types except the one marked MORI_DROP_LINE, so the guest ends up
# with a shorter file that is still non-empty - exactly what the old `test -s` check accepted.
run_case corrupt corruptscript
check "a script that arrived a line short is not run" 1 "$case_rc" \
  "$(grep -o 'did not arrive intact.*' "$work/corruptscript-run.log" 2>/dev/null | head -1)"
check "and the reason names the checksum that disagreed" 1 \
  "$([[ $(grep -c 'host md5 [0-9a-f]*, guest reported' "$work/corruptscript-run.log" 2>/dev/null || echo 0) -eq 1 ]] && echo 1 || echo 0)" \
  "$(grep -o 'host md5.*' "$work/corruptscript-run.log" 2>/dev/null | head -1)"

# The negative control for the check above: the previous revision of the harness, run against the very
# same console, had no way to see the loss. It must report a successful run, which is what shows the
# new check is the thing doing the work and not a side effect of the fake guest.
# A negative control has to be a revision that really lacks the feature. "the version at HEAD" stops
# being that the moment the fix is committed: the control then has nothing left to be negative about, and
# it either skips forever or - which is what it did here - reports the absence of a failure as a failure.
# The newest revision whose text does not contain the marker is used instead, so the control keeps working
# after the fix lands.
control_revision() { # marker outfile -> writes the newest revision lacking the marker, 1 if none
  local marker=$1 out=$2 c
  for c in $(git -C "$here/../.." rev-list HEAD -- scripts/vm/guest-run.sh); do
    if ! git -C "$here/../.." show "$c:scripts/vm/guest-run.sh" 2>/dev/null | grep -q "$marker"; then
      git -C "$here/../.." show "$c:scripts/vm/guest-run.sh" > "$out" 2>/dev/null || return 1
      echo "  control revision: ${c:0:7}, the newest scripts/vm/guest-run.sh without '$marker'" >&2
      return 0
    fi
  done
  return 1
}

if control_revision 'want_md5' "$work/guest-run-md5prev.sh"; then
  RUNNER="$work/guest-run-md5prev.sh" run_case corruptold corruptprevious
  check "the previous revision accepted that same corrupted transfer (negative control)" 0 "$case_rc" \
    "$(grep -o 'MORI_EXIT_0, output' "$work/corruptprevious-run.log" 2>/dev/null | head -1)"
else
  echo "skip the previous-revision checksum control: no revision of guest-run.sh lacks 'want_md5'"
  skip=$((skip + 1))
fi

# ---- the two things the installed-system run found broken ------------------------------------
# GUEST_ENV: an option set on the host has to arrive in the guest. The first run of
# inspect-installed.sh was launched with WRITE_CONSOLE=1 in the host environment, the guest never saw
# it, and the script reported that it had changed nothing - which the log reads as a decision rather
# than as a dropped setting. The share is the only way anything reaches a guest run, so the environment
# travels that way too, and this case only passes if it does.
GUEST_ENV="MORI_TEST_MARKER=carried" run_case real guestenv 1 0
check "GUEST_ENV reaches the guest script" 0 "$case_rc" \
  "$(grep -l 'JOURNEY_ENV=carried' "$case_out" 2>/dev/null)"
if control_revision 'GUEST_ENV' "$work/guest-run-envprev.sh"; then
  RUNNER="$work/guest-run-envprev.sh" GUEST_ENV="MORI_TEST_MARKER=carried" run_case real envprevious 1 0
  check "the previous revision dropped that same environment (negative control)" 0 "$case_rc" \
    "$(grep -o 'JOURNEY_ENV=absent' "$case_out" 2>/dev/null | head -1)"
else
  echo "skip the previous-revision environment control: no revision of guest-run.sh lacks 'GUEST_ENV'"
  skip=$((skip + 1))
fi

# A reused console is not necessarily a root console. `whoami`, `id` and `sudo` below are stand-ins on
# the fake guest's PATH so its shell can report uid 1000 until something escalates it: the harness must
# notice the uid it was told and run sudo, and the previous revision returned straight out of the reuse
# branch, after which its caller printed "root console shell is live" about a shell that could not
# create /mnt/share.
flag=$work/escalated
mkdir -p "$work/fakebin"
printf '#!/bin/sh\necho mori\n' > "$work/fakebin/whoami"
printf '#!/bin/sh\nif [ -e %s ]; then echo 0; else echo 1000; fi\n' "$flag" > "$work/fakebin/id"
printf '#!/bin/sh\n: > %s\nexit 0\n' "$flag" > "$work/fakebin/sudo"
chmod +x "$work/fakebin/whoami" "$work/fakebin/id" "$work/fakebin/sudo"

rm -f "$flag"
EXTRA_PATH="$work/fakebin" CASE_LOGIN_USER=mori run_case shelluser reuseduser 0 1
check "a reused console held by an ordinary user is escalated, not trusted" 0 "$case_rc" \
  "$(grep -l 'JOURNEY_RAN uid=0' "$case_out" 2>/dev/null)"
check "and the escalation is visible in the transcript as a sudo call" 0 "$case_rc" \
  "$(grep -o "sudo -p 'MORI_SUDOPW ' -i" "$work/reuseduser-run.log" | head -1)"

rm -f "$flag"
# The same rule as the controls above: the revision acting as a negative control is the newest one that
# really lacks the feature, chosen by a marker string, never "whatever HEAD happens to say today" - and
# never a file that stops existing mid-suite, which is how this case first failed with exit 127.
# `console_uid` arrived with the uid read-back, so the revision without it is the one that trusted whoami.
if control_revision 'console_uid' "$work/guest-run-uidprev.sh"; then
EXTRA_PATH="$work/fakebin" CASE_LOGIN_USER=mori RUNNER="$work/guest-run-uidprev.sh" run_case shelluser reusedprevious 1 1
check "the previous revision called that same user shell a root shell (negative control)" 0 "$case_rc" \
  "$(grep -l 'JOURNEY_RAN uid=1000' "$case_out" 2>/dev/null)"
# The evidence is deliberately two things at once: the run has to say it reused the console, and it must
# not have sent a sudo - a check that only counted the missing sudo would also pass on a run that never
# reached the reuse branch at all.
check "and it never sent a sudo for it (negative control)" 0 "$case_rc" \
  "$(n=$(grep -c "sudo -p 'MORI_SUDOPW ' -i" "$work/reusedprevious-run.log" 2>/dev/null || true);
     [[ ${n:-0} -eq 0 ]] && grep -o 'already holds a shell from an earlier run' "$work/reusedprevious-run.log" | head -1)"
else
  echo "skip the previous-revision uid control: no revision of guest-run.sh lacks 'console_uid'"
  skip=$((skip + 1))
fi

echo "== $pass passed, $fail failed, $skip controls unavailable"
[[ $fail -eq 0 ]]
