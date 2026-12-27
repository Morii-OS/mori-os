#!/usr/bin/env bash
# Proves the restart and shutdown observations against synthetic machines, before they are trusted on
# a boot that takes an hour.
#
# The two journeys are the ones where a wrong answer is cheapest to produce and hardest to notice: the
# evidence is the absence or presence of bytes in a transcript and of a process in the process table,
# and a check written loosely enough passes on a machine that did nothing. So every verdict below is
# run twice over in opposite directions, and each case names the mistake it exists to catch:
#
#   R1 a machine that boots again                  -> ok
#   R2 a boot banner left by the FIRST boot        -> fail  (the offset must scope the search)
#   R3 a machine that ends instead of rebooting,
#      started with -no-reboot                     -> blocked, not ok and not a false failure
#   R4 the same without -no-reboot                 -> fail  (a vanished machine is not a restart)
#   S1 a machine QEMU stopped on the guest's word  -> ok
#   S2 a machine still running at the deadline     -> fail
#   S3 a machine this host killed with its timeout -> fail  (exit 124 is not a shutdown)
#   S4 a machine that came back up                 -> fail  (a reboot is not a power off)
#
#   test-power-harness.sh [WORKDIR]
set -Euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
work=${1:-/tmp/mori-power-selftest}
rm -rf "$work"; mkdir -p "$work"

POWER_SOURCE_ONLY=1 source "$here/power-journeys.sh"
declare -f observe_restart >/dev/null || { echo "FAIL observe_restart was not loaded" >&2; exit 1; }
declare -f observe_shutdown >/dev/null || { echo "FAIL observe_shutdown was not loaded" >&2; exit 1; }

pass=0; fail=0
# boot: lines written before the request (a normal boot's own traffic, including the firmware banner
# that boot produced) and lines written after it. A case that wants no new boot simply leaves `after`
# holding ordinary chatter.
seed() {
  local name=$1 before=$2 after=$3 noreboot=$4 exitline=$5
  local f=$work/$name-serial.log
  : > "$f"
  if [[ $before == banner ]]; then
    printf 'BdsDxe: loading Boot0001 "UEFI QEMU DVD-ROM" from PciRoot(0x0)\r\n' >> "$f"
    printf 'BdsDxe: starting Boot0001 "UEFI QEMU DVD-ROM" from PciRoot(0x0)\r\n' >> "$f"
  fi
  printf 'systemd[1]: Reached target Multi-User System.\r\nmori login: ' >> "$f"
  T0=$(wc -c < "$f")
  [[ -z $after ]] || printf '%s\r\n' "$after" >> "$f"
  printf '%s' "qemu-system-x86_64 -name mori-power -machine q35 $noreboot" > "$work/$name-boot.log.cmdline"
  : > "$work/$name-boot.log"
  [[ -z $exitline ]] || printf '== %s after 900s window\n' "$exitline" >> "$work/$name-boot.log"
}

FRESH='BdsDxe: loading Boot0001 "UEFI QEMU DVD-ROM" from PciRoot(0x0)
BdsDxe: starting Boot0001 "UEFI QEMU DVD-ROM" from PciRoot(0x0)'
CHATTER='systemd-shutdown: Sending SIGTERM to remaining processes.
Broadcast message from root@cutefish: The system will change state very soon.'

check() { # case journey verdict
  local name=$1 kind=$2 want=$3
  if [[ ${POWER_VERDICT:-none} == "$want" ]]; then
    echo "ok   $name: $kind reported $want"
    echo "        $(printf '%s | ' "${POWER_EVIDENCE[@]}")"
    pass=$((pass + 1))
  else
    echo "FAIL $name: $kind reported ${POWER_VERDICT:-none}, expected $want"
    echo "        $(printf '%s | ' "${POWER_EVIDENCE[@]:-}")"
    fail=$((fail + 1))
  fi
}

# ---- restart ------------------------------------------------------------------------
seed R1 banner "$FRESH" "" ""
sleep 300 & r1pid=$!
observe_restart "$work/R1-serial.log" "$T0" "$r1pid" 5 "$work/R1-boot.log"
check R1 restart ok; kill "$r1pid" 2>/dev/null || true

# R2 is the offset control: the transcript holds a real firmware banner, from the boot that happened
# before the request. A search that ignored the offset would call this a restart.
seed R2 banner "$CHATTER" "" ""
sleep 300 & r2pid=$!
observe_restart "$work/R2-serial.log" "$T0" "$r2pid" 5 "$work/R2-boot.log"
check R2 restart fail
if grep -q 'BdsDxe: starting Boot' "$work/R2-serial.log"; then
  echo "ok   R2 really did contain a banner, so the failure above came from scoping and not an empty log"
  pass=$((pass + 1))
else
  echo "FAIL R2 had no banner at all: it tested nothing about the offset"
  fail=$((fail + 1))
fi
kill "$r2pid" 2>/dev/null || true

# R3: -no-reboot means QEMU exits on a guest restart. Naming that is a `blocked`, because the request
# was obeyed and this configuration simply cannot show the second boot.
seed R3 banner "$CHATTER" "-no-reboot" "qemu exited 0"
sleep 0.2 & r3pid=$!; wait "$r3pid" 2>/dev/null || true
observe_restart "$work/R3-serial.log" "$T0" "$r3pid" 5 "$work/R3-boot.log"
check R3 restart blocked

# R4: the same vanished process with no -no-reboot to blame.
seed R4 banner "$CHATTER" "" "qemu exited 0"
sleep 0.2 & r4pid=$!; wait "$r4pid" 2>/dev/null || true
observe_restart "$work/R4-serial.log" "$T0" "$r4pid" 5 "$work/R4-boot.log"
check R4 restart fail

# ---- shutdown -----------------------------------------------------------------------
seed S1 banner "$CHATTER" "" "qemu exited 0"
sleep 0.2 & s1pid=$!; wait "$s1pid" 2>/dev/null || true
observe_shutdown "$work/S1-serial.log" "$T0" "$s1pid" 5 "$work/S1-boot.log"
check S1 shutdown ok

seed S2 banner "$CHATTER" "" ""
sleep 300 & s2pid=$!
observe_shutdown "$work/S2-serial.log" "$T0" "$s2pid" 5 "$work/S2-boot.log"
check S2 shutdown fail
kill "$s2pid" 2>/dev/null || true

# S3: boot-iso.sh wraps QEMU in `timeout -s INT`, which exits 124 when the window runs out. A machine
# this host killed is not a machine that shut down.
seed S3 banner "$CHATTER" "" "qemu exited 124"
sleep 0.2 & s3pid=$!; wait "$s3pid" 2>/dev/null || true
observe_shutdown "$work/S3-serial.log" "$T0" "$s3pid" 5 "$work/S3-boot.log"
check S3 shutdown fail

# S4: a reboot also stops QEMU when -no-reboot is in force; the banner says which happened.
seed S4 banner "$FRESH" "" "qemu exited 0"
sleep 0.2 & s4pid=$!; wait "$s4pid" 2>/dev/null || true
observe_shutdown "$work/S4-serial.log" "$T0" "$s4pid" 5 "$work/S4-boot.log"
check S4 shutdown fail

# The request script has to arrive at the guest with its action intact, and the host has to build that
# file the way the run does.
req=$work/request.sh
{ printf 'set -- %q\n' shutdown; cat "$here/power-in-guest.sh"; } > "$req"
if head -1 "$req" | grep -qF "set -- shutdown" && grep -q 'org.cutefish.Session /Session org.cutefish.Session' "$req"; then
  echo "ok   the generated request sets the action and still calls the session interface"; pass=$((pass + 1))
else
  echo "FAIL the generated request script is not what power-in-guest.sh should have become"; fail=$((fail + 1))
fi
# An unknown action must be refused rather than defaulting to something destructive.
if bash "$here/power-in-guest.sh" hibernate > "$work/badaction.out" 2>&1; then rc=0; else rc=$?; fi
if grep -q 'POWER_BAD_ACTION' "$work/badaction.out" && [[ $rc == 2 ]]; then
  echo "ok   an unknown power action is refused (rc $rc)"; pass=$((pass + 1))
else
  echo "FAIL an unknown power action was not refused: rc $rc, $(tail -1 "$work/badaction.out")"; fail=$((fail + 1))
fi
# With no session bus the script says so instead of pretending a request was made.
if JOURNEY_USER=mori-no-such-user bash "$here/power-in-guest.sh" restart > "$work/nobus.out" 2>&1; then rc=0; else rc=$?; fi
if grep -qE 'POWER_NO_SESSION|session user: mori-no-such-user uid=none' "$work/nobus.out"; then
  echo "ok   no session bus is reported as no session bus (rc $rc)"; pass=$((pass + 1))
else
  echo "FAIL the missing-bus case did not say what was missing: $(tail -2 "$work/nobus.out" | tr '\n' ' ')"; fail=$((fail + 1))
fi

echo "== $pass passed, $fail failed"
[[ $fail -eq 0 ]]
