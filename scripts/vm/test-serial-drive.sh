#!/usr/bin/env bash
# Self-test for scripts/vm/serial-drive.py - the process that owns the guest's serial socket.
#
# Why this exists. A validation run of the live image typed a 425-line guest script into the
# console and stopped dead at line 425: the driver exited with
# "error: send failed: [Errno 11] Resource temporarily unavailable", which took the reader of the
# input fifo with it, so the host then reported "nothing is reading the pipe, the guest or its
# driver is gone" and the whole Gate D run was lost. Errno 11 is EAGAIN: the socket buffer was
# simply full because the guest was reading its serial port more slowly than the host was typing.
# The driver holds the socket non-blocking so that logging can never stall, and then treated the one
# symptom of that choice as a fatal console error. Nothing was wrong with the guest.
#
# The behaviour under test is therefore two-sided, and both halves are checked: a console that falls
# behind must be waited for rather than aborted, and a console that has genuinely stopped must still
# be reported as dead instead of being waited on forever.
#
# Run with DRIVER=<path> to point it at another copy of the driver. The previous revision fails the
# first case, which is the negative control recorded in PHASE4-VM-VALIDATION.md:
#
#   git show HEAD~1:scripts/vm/serial-drive.py > /tmp/old-driver.py
#   DRIVER=/tmp/old-driver.py bash scripts/vm/test-serial-drive.sh
#
# Exit codes: 0 all cases passed, 1 a case failed, 2 the harness could not start.
set -Eeuo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
driver=${DRIVER:-$here/serial-drive.py}
[[ -r $driver ]] || { echo "cannot read driver: $driver" >&2; exit 2; }

work=$(mktemp -d /tmp/serial-drive-selftest.XXXXXX)
trap 'rm -rf "$work"' EXIT
pass=0 fail=0

note() { echo "   $*"; }
check() { # name want got evidence
  local name=$1 want=$2 got=$3 evidence=${4:-}
  if [[ $got == "$want" ]]; then
    echo "ok   $name"; pass=$((pass + 1))
  else
    echo "FAIL $name: wanted [$want], got [$got]${evidence:+; $evidence}"; fail=$((fail + 1))
  fi
}
alive() { kill -0 "$1" 2>/dev/null; }

# The fake console. It binds the socket QEMU would own. In `stall` mode it accepts the connection,
# stops reading for a while - the shape of a guest busy with a slow script - and then drains
# everything to a file. In `deaf` mode it accepts and never reads at all: a dead console.
cat > "$work/console.py" <<'PYEOF'
import os, socket, sys, time

sock_path, mode, sink = sys.argv[1], sys.argv[2], sys.argv[3]
wait = float(sys.argv[4]) if len(sys.argv) > 4 else 10.0

srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
try:
    # A small receive buffer makes the full-socket condition arrive after a few tens of kilobytes
    # rather than the ~200 KB allowed by default. If a platform refuses this the test still works,
    # it just has to send more bytes first.
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_RCVBUF, 8192)
except OSError:
    pass
srv.bind(sock_path)
srv.listen(1)
conn, _ = srv.accept()
conn.setblocking(False)

if mode == "deaf":
    with open(sink + ".ready", "w") as fh:
        fh.write("listening and refusing to read\n")
    time.sleep(wait)          # present, connected, and completely unresponsive
    sys.exit(0)

total = 0
with open(sink, "wb") as out:
    out.close()
    while True:
        try:
            data = conn.recv(65536)
        except BlockingIOError:
            # The point of the stall: nothing is being taken, and a driver that cannot wait for this
            # gives up right here in the real run. The sleep is what creates the condition.
            if total == 0 and not os.path.exists(sink + ".stalled"):
                time.sleep(wait)
                open(sink + ".stalled", "w").write("1")
            continue
        except OSError:
            break
        if not data:
            break
        with open(sink, "ab") as out:
            out.write(data)
        total += len(data)
        if total > 4_000_000:
            break
PYEOF

# Enough script to overflow the console buffer: ~500 KB, far past any AF_UNIX limit, so a driver that
# cannot wait for the guest is guaranteed to hit the condition being tested.
python3 -c 'import sys
for i in range(4000):
    sys.stdout.write("echo MoriLine_%04d_with_padding_to_make_the_line_long_enough_to_matter\n" % i)' \
  > "$work/script"
# What the driver is expected to deliver: every non-empty line plus the CR it appends.
want_bytes=$(python3 - "$work/script" <<'PYEOF'
import sys
src = open(sys.argv[1], "rb").read()
sys.stdout.write(str(len(b"".join(l + b"\r" for l in src.split(b"\n") if l))))
PYEOF
)
note "driver under test: $driver"
note "input: $(wc -l < "$work/script") lines, $want_bytes bytes expected at the console"

# ---------------------------------------------------------------- case 1: a console that falls behind
fifo=$work/slow.in log=$work/slow.log sock=$work/slow.sock got=$work/slow.received
rm -f "$sock"; mkfifo "$fifo"; : > "$log"
python3 "$work/console.py" "$sock" stall "$got" 10 > "$work/slow.console.log" 2>&1 &
console=$!
for _ in $(seq 1 40); do [[ -S $sock ]] && break; sleep 0.25; done
[[ -S $sock ]] || { echo "harness could not start the fake console" >&2; exit 2; }

SERIAL_DRIVE_SEND_WAIT=180 python3 "$driver" "$sock" "$log" "$fifo" > "$work/slow.driver.log" 2>&1 &
drv=$!
# The writer blocks while the driver is holding a line back; that is the mechanism, so it runs aside.
timeout 300 sh -c 'cat "$1" > "$2"' _ "$work/script" "$fifo" &
writer=$!

# Poll rather than wait: the driver is a long-lived process that only ends when the console does, so
# "did the driver survive the stall" and "did everything arrive" both have to be observed while it
# is still running.
verdict=timeout
for _ in $(seq 1 240); do
  alive "$drv" || { verdict=died; break; }
  have=0; [[ -f $got ]] && have=$(wc -c < "$got")
  (( have >= want_bytes )) && { verdict=delivered; break; }
  sleep 0.5
done
stall_seen=no; [[ -f $got.stalled ]] && stall_seen=yes
check "the fake console really did stop reading, so the condition was exercised" yes "$stall_seen" \
  "no stall was ever reached - the buffer never filled"

final_driver_rc=0
kill "$drv" 2>/dev/null || true; wait "$drv" 2>/dev/null || final_driver_rc=$?
kill "$writer" 2>/dev/null || true; wait "$writer" 2>/dev/null || true
kill "$console" 2>/dev/null || true; wait "$console" 2>/dev/null || true
rm -f "$fifo"

check "a console that falls behind is waited for, not aborted" delivered "$verdict" \
  "driver log: $(tail -2 "$work/slow.driver.log" 2>/dev/null | tr '\n' ' ') (driver exited $final_driver_rc)"

# The byte-for-byte comparison is what a count cannot do: a driver that retried a partially accepted
# line would deliver MORE than it was given, and one that gave up would deliver less.
compare_rc=0
python3 - "$work/script" "$got" <<'PYEOF' || compare_rc=$?
import os, sys
src, got_path = sys.argv[1], sys.argv[2]
want = b"".join(l + b"\r" for l in open(src, "rb").read().split(b"\n") if l)
got = open(got_path, "rb").read() if os.path.exists(got_path) else b""
bad = next((i for i in range(min(len(want), len(got))) if want[i] != got[i]), None)
print("   expected=%d delivered=%d first_mismatch=%s"
      % (len(want), len(got), "none" if bad is None else bad))
sys.exit(0 if want == got else 1)
PYEOF
check "every byte reached the console in order, with nothing duplicated or dropped" 0 "$compare_rc"

marked=$(grep -c 'for the guest to catch up' "$log" || true)
check "the stall is recorded in the transcript as evidence" 1 "$([[ $marked -gt 0 ]] && echo 1 || echo 0)" \
  "found $marked marked lines"

# ------------------------------------------------------------------- case 2: a console that is dead
fifo=$work/deaf.in log=$work/deaf.log sock=$work/deaf.sock got=$work/deaf.received
rm -f "$sock"; mkfifo "$fifo"; : > "$log"
python3 "$work/console.py" "$sock" deaf "$got" 120 > "$work/deaf.console.log" 2>&1 &
console=$!
for _ in $(seq 1 40); do [[ -S $sock ]] && break; sleep 0.25; done
SERIAL_DRIVE_SEND_WAIT=5 python3 "$driver" "$sock" "$log" "$fifo" > "$work/deaf.driver.log" 2>&1 &
drv=$!
timeout 120 sh -c 'cat "$1" > "$2"' _ "$work/script" "$fifo" &
writer=$!
started=$SECONDS
rc=0; wait "$drv" || rc=$?
elapsed=$((SECONDS - started))
kill "$writer" 2>/dev/null || true; wait "$writer" 2>/dev/null || true
kill "$console" 2>/dev/null || true; wait "$console" 2>/dev/null || true
rm -f "$fifo"

check "a console that accepts nothing is still reported as dead" 1 "$rc" \
  "$(tail -1 "$work/deaf.driver.log" 2>/dev/null)"
named=$(grep -c 'console stopped accepting input' "$work/deaf.driver.log" || true)
check "and it names the fault instead of an errno" 1 "$([[ $named -gt 0 ]] && echo 1 || echo 0)" \
  "$(cat "$work/deaf.driver.log" 2>/dev/null | head -3 | tr '\n' ' ')"
check "it gives up inside its deadline rather than hanging" yes \
  "$([[ $elapsed -le 60 ]] && echo yes || echo no)" "took ${elapsed}s with a 5s deadline"

echo "== serial-drive.py self-test: $pass passed, $fail failed"
(( fail == 0 ))
