#!/usr/bin/env bash
# Proves install-in-guest.sh against a stand-in installer service, before any of it is trusted in a VM.
#
# Booting this image under TCG costs the better part of an hour, so the D-Bus encoding, the two probes
# and the wait-for-finish loop have to be known good before a boot is spent on them. install-in-guest.sh
# drives the installer over its real interface, so the test needs a service on a bus: this starts
# fake-installer-service.py on a private bus and points busctl's system bus at it through
# DBUS_SYSTEM_BUS_ADDRESS, then runs the harness against it in three modes.
#
# Needs dbus-python for whichever python PYTHON names (on this host python3 is 3.12 while python3-dbus is
# built for 3.10), and a real block device for the size guard, because the script asks the kernel rather
# than a file. Nothing here writes to that device: the last step of the harness looks for an installed
# system by partition label and finds none, which is the correct answer in a test like this.
#
#   test-install-harness.sh [ok|incomplete|nooffer]        KEEP=1 to keep the transcript
#
# What each mode is for:
#   ok         the whole path runs; the service reports seven keys of type string (a name with a space in
#              it included), the install is accepted, Progress and Finished are captured, and the script
#              ends by failing on "no partition labelled Mori" - the only honest outcome here.
#   incomplete the service refuses with the installer's own "Incomplete options", and the script must
#              blame the encoding rather than the installer.
#   nooffer    the service reports a different disk, and the script must stop before calling Install.
#   oracle     does not run the harness at all: it calls the stub directly with two spellings of the
#              same dictionary and measures whether the stub can tell them apart. It cannot, which is
#              recorded as a limit on what a passing `ok` run means - see scripts/vm/probe-install-call.sh.
#
# A harness that cannot fail is not evidence, so the second and third modes are what make the first one
# mean something.
set -uo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
mode=${1:-ok}
python=${PYTHON:-$(command -v python3.10 || command -v python3)}
work=$(mktemp -d /tmp/mori-installer-harness.XXXXXX)
transcript=$work/transcript.log
trap '[[ ${KEEP:-0} == 1 ]] || rm -rf "$work"' EXIT

case $mode in ok | incomplete | nooffer | oracle) ;; *) echo "usage: test-install-harness.sh [ok|incomplete|nooffer|oracle]" >&2; exit 2 ;; esac
"$python" -c "import dbus" 2>/dev/null || { echo "no dbus-python for $python; set PYTHON to one that has it" >&2; exit 2; }

mkdir -p "$work/medium/live"
: > "$work/medium/live/filesystem.squashfs"

# The size guard reads a real disk, because the script asks the kernel for a block device rather than a
# file. lsblk is filtered by size so a zero-length zram is not chosen - on this host the first disk in
# list order is exactly that, and the harness then stops at its own size guard, which is the guard
# working, not the test. DISK= overrides.
disk=${DISK:-$(lsblk -dnb -o NAME,TYPE,SIZE 2>/dev/null | awk '$2=="disk" && $3>=16000000000 {print "/dev/" $1; exit}')}
[[ -n $disk ]] || { echo "no block device of at least 16 GB to point the size guard at" >&2; exit 2; }

# dbus-run-session only sets the session address; busctl reads the system one, so it is inside the
# session shell - not in this one, where the variable is not set yet - that the two are joined.
FAKE_MODE=$mode FAKE_ON=system FAKE_LOG="$work/arrived.log" WORK="$work" PYTHON="$python" \
STUB="$here/fake-installer-service.py" HARNESS="$here/install-in-guest.sh" DISK="$disk" \
MEDIUM="$work/medium" SQUASHFS="$work/medium/live/filesystem.squashfs" TIMEOUT=180 \
dbus-run-session -- bash -c '
    export DBUS_SYSTEM_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS"
    "$PYTHON" "$STUB" > "$WORK/stub.log" 2>&1 &
    stub=$!
    for i in 1 2 3 4 5 6 7 8 9 10; do
        if busctl --no-pager list 2>/dev/null | grep -q org.cutefish.Installer; then break; fi
        sleep 1
    done
    if ! busctl --no-pager list | grep -q org.cutefish.Installer; then
        echo "STUB DID NOT START"; cat "$WORK/stub.log"; kill "$stub" 2>/dev/null; exit 3
    fi
    if [ "$FAKE_MODE" = oracle ]; then
        # The stub is asked the same question twice, and the only thing that differs is how busctl is
        # told to box the values. Both calls name a disk that cannot exist, so the answer of the stub is
        # the measurement: "Not a disk ..." means the dictionary was read and the disk key was found.
        for spelling in plain mangled; do
            # The six keys the stub requires, same values both times, so only the encoding differs -
            # the same six that scripts/vm/probe-install-call.sh sends to the real service.
            if [ "$spelling" = mangled ]; then
                args=(a{sv} 6 disk v s /dev/mori-oracle-probe fullName v s "Mori Tester" userName v s mori \
                      password v s oracle-not-a-real-password hostName v s mori-vm timeZone v s Etc/UTC)
            else
                args=(a{sv} 6 disk s /dev/mori-oracle-probe fullName s "Mori Tester" userName s mori \
                      password s oracle-not-a-real-password hostName s mori-vm timeZone s Etc/UTC)
            fi
            echo "== oracle: $spelling"
            busctl --no-pager --timeout=30 call org.cutefish.Installer /org/cutefish/Installer \
                org.cutefish.Installer Install "${args[@]}" > "$WORK/oracle-$spelling.txt" 2>&1 || true
            head -3 "$WORK/oracle-$spelling.txt"
            echo "== oracle: end-$spelling"
        done
    else
        bash "$HARNESS" "$DISK" harness-password
        echo "== harness exit $?"
    fi
    kill "$stub" 2>/dev/null
    echo "== what the service received"
    cat "$WORK/arrived.log" 2>/dev/null || echo "(the service was never called)"
' > "$transcript" 2>&1

sed 's/^/  /' "$transcript"
echo "== transcript: $transcript"

# Every check reads the transcript file. Never `printf "$out" | grep -q`: grep -q closes the pipe early,
# the writer dies of SIGPIPE, and pipefail then reports a match as a failure - a false failure already
# hit twice elsewhere in this phase.
failed=0
ok() { echo "ok      $1"; }
bad() { echo "FAILED  $1"; failed=1; }
have() { grep -q -- "$1" "$transcript"; }

if [[ $mode == ok ]]; then
    have "probe 1 ok" && ok "the bad-disk probe reported the installer's own answer" || bad "the bad-disk probe did not report the expected answer"
    have "probe 2 ok" && ok "the username probe got past the disk lookup" || bad "the username probe did not get past the disk lookup"
    n=$(grep -c "type=String value=" "$transcript")
    if (( n >= 21 )); then ok "21 option values arrived as strings across three calls (measured $n)"; else bad "only $n of the 21 expected option values arrived as strings"; fi
    have "INSTALL_FAILED no installed system" && ok "it stopped at the disk, where a test with no real install must stop" || bad "it did not reach the disk check"
    have "Member=Finished" && ok "the Finished signal was captured from the bus" || bad "the Finished signal was not captured"
    have "installing onto $disk" && ok "the real Install call was made" || bad "the real Install call was never made"
else
    if [[ $mode != oracle ]]; then
        have "== harness exit 1" && ok "the harness exited non-zero" || bad "the harness exited 0, so the negative control proves nothing"
    fi
fi
if [[ $mode == oracle ]]; then
    # Two measurements, and the point is the comparison, not either one alone.
    plain=$(awk '/== oracle: plain/,/== oracle: end-plain/' "$transcript" | grep -c "Not a disk the system can be installed on: /dev/mori-oracle-probe")
    mangled=$(awk '/== oracle: mangled/,/== oracle: end-mangled/' "$transcript" | grep -c "Not a disk the system can be installed on: /dev/mori-oracle-probe")
    (( plain == 1 )) && ok "the stub read the plain spelling (a{sv} with unboxed values)" || bad "the stub did not read the plain spelling, so this run measured nothing"
    (( mangled == 1 )) && ok "the stub read the mangled spelling too - it cannot discriminate a double-boxed variant" || bad "the stub rejected the mangled spelling: it is now an encoding oracle, so re-read the note in install-in-guest.sh"
    n=$(grep -c "type=String value=" "$transcript")
    (( n >= 12 )) && ok "all $n values of both calls decoded to strings for the stub, while the real installer answered Incomplete options to the mangled one" || bad "only $n values arrived as strings, expected at least 12"
    echo "== limitation recorded: a passing run of this stub says nothing about whether Qt can read the"
    echo "   dictionary. The encoding is proved against the real service only, in scripts/vm/probe-install-call.sh."
fi
if [[ $mode == incomplete ]]; then
    have "MORI_INSTALL_FAILED the options did not arrive" && ok "a service reporting incomplete options is blamed on the encoding, not the installer" || bad "it did not diagnose the encoding"
    have "installing onto" && bad "it went on to call the real install" || ok "it never reached the real install"
fi
if [[ $mode == nooffer ]]; then
    have "MORI_INSTALL_FAILED the installer does not offer" && ok "a disk the installer does not report stops the run" || bad "it did not stop on an unoffered disk"
    have "probe bad disk" && bad "it called Install anyway" || ok "no Install call was made"
fi

echo "== $mode: $( (( failed == 0 )) && echo pass || echo FAIL )"
exit $failed
