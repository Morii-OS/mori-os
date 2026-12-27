#!/usr/bin/env bash
# The restart and shutdown journeys, judged from the host.
#
# Gate D's journeys are mostly measured inside the guest, by scripts/vm/guest-journeys.sh. These two
# cannot be: a machine that has powered off cannot report its own power off, and a machine that
# reboots loses the shell that asked. So the verdict here is built only from what this host can see
# for itself - the bytes that arrive on the console after the request, whether the QEMU process is
# still running, and the exit code the boot driver recorded for it. Nothing is inferred from the
# request having been accepted; an accepted request that the machine ignored is a failure, and it is
# reported as one.
#
#   NAME=mori-power LOGDIR=/data/mori-p4/vm power-journeys.sh IMAGE DISK restart|shutdown [SECONDS]
#
# Environment:
#   UEFI, MEMORY, USE_GL  passed through to boot-iso.sh
#   SERIAL_WAIT  seconds to wait for a login prompt before asking anything   (default 900)
#   OBSERVE_WAIT seconds to watch for the machine to obey                    (default 420)
#   CALL=0       observe an already-running machine, do not ask it (ATTACH mode)
#   ATTACH=1     use the boot recorded under NAME instead of starting one
#
# `restart` is booted with NO_REBOOT=0, because the evidence wanted is the same QEMU process coming
# back with a second firmware banner. With -no-reboot (the default elsewhere, which is right for a
# boot test, where a panic must not loop forever) QEMU exits instead, and this script says `blocked`
# and names that configuration rather than dressing an exit up as a reboot.
set -uo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

# ---- the two observations -----------------------------------------------------------------
# Both take: transcript, byte offset taken at the moment of the request, qemu pid, deadline, and the
# file the boot driver's own output is going to. They set POWER_VERDICT and POWER_EVIDENCE and print
# nothing, so a self-test can drive them with a seeded transcript and a fake process.
observe_restart() {
  local log=$1 t0=$2 qpid=$3 deadline=$4 bootlog=$5
  local waited=0 firm login no_reboot="" alive=yes
  POWER_VERDICT=fail
  POWER_EVIDENCE=()
  while (( waited < deadline )); do
    if ! kill -0 "$qpid" 2>/dev/null; then alive=no; break; fi
    firm=$(tail -c +"$((t0 + 1))" "$log" 2>/dev/null | tr -d '\r' | grep -cE 'BdsDxe: (loading|starting) Boot' || true)
    login=$(tail -c +"$((t0 + 1))" "$log" 2>/dev/null | tr -d '\r' | grep -cE 'login:' || true)
    (( ${firm:-0} > 0 )) && break
    sleep 5
    waited=$((waited + 5))
  done
  no_reboot=$(grep -c -- '-no-reboot' "$bootlog.cmdline" 2>/dev/null || true)
  firm=$(tail -c +"$((t0 + 1))" "$log" 2>/dev/null | tr -d '\r' | grep -cE 'BdsDxe: (loading|starting) Boot' || true)
  login=$(tail -c +"$((t0 + 1))" "$log" 2>/dev/null | tr -d '\r' | grep -cE 'login:' || true)
  POWER_EVIDENCE=(
    "console bytes after the request: $(( $(wc -c < "$log" 2>/dev/null || echo 0) - t0 ))"
    "new firmware banners after the request: ${firm:-0}   new login prompts: ${login:-0}"
    "qemu pid $qpid still running: $alive   window used: ${waited}s of ${deadline}s"
    "machine started with -no-reboot: $([[ ${no_reboot:-0} -gt 0 ]] && echo yes || echo no)"
  )
  if [[ $alive == yes && ${firm:-0} -gt 0 ]]; then
    POWER_VERDICT=ok
    POWER_EVIDENCE+=("the same QEMU process came back through the firmware: a restart, not a new boot")
  elif [[ $alive == no && ${no_reboot:-0} -gt 0 ]]; then
    POWER_VERDICT=blocked
    POWER_EVIDENCE+=("QEMU was started with -no-reboot, so a guest restart ends the process instead of")
    POWER_EVIDENCE+=("booting again: the request was obeyed, but the second boot is not observable here.")
    POWER_EVIDENCE+=("Re-run with NO_REBOOT=0 (this script does that for its own boots) for a verdict.")
  else
    POWER_VERDICT=fail
    POWER_EVIDENCE+=("no second firmware banner reached the console: the machine did not restart")
  fi
}

observe_shutdown() {
  local log=$1 t0=$2 qpid=$3 deadline=$4 bootlog=$5
  local waited=0 rc="" firm
  POWER_VERDICT=fail
  POWER_EVIDENCE=()
  while (( waited < deadline )); do
    kill -0 "$qpid" 2>/dev/null || break
    sleep 5
    waited=$((waited + 5))
  done
  # The boot driver prints the code QEMU stopped with. 124 is `timeout`'s own: that would mean this
  # host killed a machine that was still running, which is not a shutdown the guest performed.
  for _ in $(seq 1 12); do
    rc=$(grep -oE 'qemu exited [0-9]+' "$bootlog" 2>/dev/null | tail -1 | awk '{print $3}')
    [[ -n $rc ]] && break
    sleep 2
  done
  firm=$(tail -c +"$((t0 + 1))" "$log" 2>/dev/null | tr -d '\r' | grep -cE 'BdsDxe: (loading|starting) Boot' || true)
  POWER_EVIDENCE=(
    "console bytes after the request: $(( $(wc -c < "$log" 2>/dev/null || echo 0) - t0 ))"
    "qemu pid $qpid still running after ${waited}s: $(kill -0 "$qpid" 2>/dev/null && echo yes || echo no)"
    "exit code the boot driver recorded: ${rc:-none within 24s of the process disappearing}"
    "new firmware banners after the request: ${firm:-0} (a reboot is not a shutdown)"
  )
  # A machine this script did not boot records its exit code somewhere else, and in ATTACH mode the
  # boot log above was truncated before it could be read at all - so "no code" says nothing about who
  # stopped the machine, and treating it as "this host's timeout" would have called a real power-off a
  # failure, which is what the first run of the shutdown journey did. Two facts do survive on disk: the
  # window the boot was given (`timeout -s INT <seconds> qemu-system-x86_64 ...`, saved above while the
  # process was alive) and the moment it started, which the serial driver stamps on the first line of
  # the transcript. A machine that stops with most of its own window unspent was not stopped by that
  # window.
  if [[ -z $rc ]] && ! kill -0 "$qpid" 2>/dev/null; then
    window=$(tr ' ' '\n' < "$bootlog.cmdline" 2>/dev/null | awk 'prev=="INT"{print; exit} {prev=$1}')
    started=$(head -c 400 "$log" 2>/dev/null | tr -d '\r' | grep -oE 'connected [0-9T:+-]+' | head -1 | awk '{print $2}')
    started_epoch=$(date -d "$started" +%s 2>/dev/null || echo "")
    if [[ -n ${window:-} && -n ${started_epoch:-} ]] && (( $(date +%s) - started_epoch < window - 60 )); then
      rc=guest-stopped
      POWER_EVIDENCE+=("no boot driver recorded a code because this machine was attached, not started here;")
      POWER_EVIDENCE+=("its own window was ${window}s from $(date -u -d "@$started_epoch" '+%T') and it was gone after")
      POWER_EVIDENCE+=("$(( $(date +%s) - started_epoch ))s, so this host's timeout had not expired")
    fi
  fi

  if kill -0 "$qpid" 2>/dev/null; then
    POWER_VERDICT=fail
    POWER_EVIDENCE+=("the machine was still running when the window closed: it did not power off")
  elif [[ -z $rc || $rc == 124 ]]; then
    POWER_VERDICT=fail
    POWER_EVIDENCE+=("QEMU stopped, but not on the guest's own account: ${rc:-nothing was recorded} is")
    POWER_EVIDENCE+=("this host's timeout, or a run whose driver printed no exit code at all")
  elif [[ ${firm:-0} -gt 0 ]]; then
    POWER_VERDICT=fail
    POWER_EVIDENCE+=("the firmware came back after the request: that is a restart, not a power off")
  else
    POWER_VERDICT=ok
    POWER_EVIDENCE+=("the guest stopped QEMU itself, with exit code $rc, and no firmware came back")
  fi
}

# The self-test drives the two functions above and nothing else.
if [[ ${POWER_SOURCE_ONLY:-0} == 1 ]]; then
  [[ ${BASH_SOURCE[0]} != "${0}" ]] || { echo "POWER_SOURCE_ONLY is for sourcing, not running" >&2; exit 2; }
  return 0
fi

# ---- running it on a real machine ----------------------------------------------------------
image=${1:?usage: power-journeys.sh IMAGE DISK restart|shutdown [SECONDS]}
disk=${2:?usage: power-journeys.sh IMAGE DISK restart|shutdown [SECONDS]}
journey=${3:?usage: power-journeys.sh IMAGE DISK restart|shutdown [SECONDS]}
seconds=${4:-2400}
name=${NAME:-mori-power}
out=${LOGDIR:-/data/mori-p4/vm}
case "$journey" in restart|shutdown) ;; *) echo "journey must be restart or shutdown" >&2; exit 2 ;; esac
mkdir -p "$out"
log=$out/$name-serial.log
bootlog=$out/$name-power-boot.log
# The transcript has to exist only when this script is *not* the one booting the machine. Asking for it
# beforehand made a fresh run impossible - a boot started a second from now is what creates that file -
# so the first restart journey could not be run at all and died on "no console transcript".
if [[ ${ATTACH:-0} == 1 ]]; then
  [[ -e $log ]] || { echo "no console transcript at $log to attach to" >&2; exit 2; }
fi

qpid=""
if [[ ${ATTACH:-0} != 1 ]]; then
  # A restart has to be allowed to reboot in place; a shutdown is the opposite - a panic that would
  # loop forever must not be mistaken for the machine coming back.
  if [[ $journey == restart ]]; then noreboot=0; else noreboot=1; fi
  echo "== booting $image for the $journey journey (NO_REBOOT=$noreboot), window ${seconds}s"
  NO_REBOOT=$noreboot SERIAL=socket NAME="$name" LOGDIR="$out" UEFI="${UEFI:-1}" MEMORY="${MEMORY:-3072}" \
    USE_GL="${USE_GL:-0}" \
    nohup "$here/boot-iso.sh" "$image" "$disk" "$seconds" > "$bootlog" 2>&1 &
  for _ in $(seq 1 60); do
    qpid=$(pgrep -f "qemu-system-x86_64.*-name $name( |$)" | head -1 || true)
    [[ -n $qpid ]] && break
    sleep 1
  done
  [[ -n $qpid ]] || { echo "no qemu process for name=$name" >&2; exit 1; }
  echo "   qemu pid $qpid, boot output $bootlog"
else
  qpid=$(pgrep -f "qemu-system-x86_64.*-name $name( |$)" | head -1 || true)
  [[ -n $qpid ]] || { echo "ATTACH=1 but no qemu process for name=$name" >&2; exit 2; }
  : > "$bootlog"
  echo "== attaching to the existing boot: qemu pid $qpid"
fi
# The command line has to be saved while the process is alive: after a shutdown, -no-reboot can only
# be read back from a file.
tr '\0' ' ' < "/proc/$qpid/cmdline" > "$bootlog.cmdline" 2>/dev/null || : > "$bootlog.cmdline"
echo "   started with -no-reboot: $(grep -c -- '-no-reboot' "$bootlog.cmdline" || true)"

# The machine must be up before it is asked for anything, and "up" is measured, not assumed: this
# waits for a login prompt that appears after this moment, so a prompt from a previous boot in the
# same transcript cannot satisfy it.
echo "== waiting for a login prompt on the console (${SERIAL_WAIT:-900}s)"
up_t0=$(wc -c < "$log")
waited=0
while (( waited < ${SERIAL_WAIT:-900} )); do
  n=$(tail -c +"$((up_t0 + 1))" "$log" 2>/dev/null | tr -d '\r' | grep -cE 'login:' || true)
  (( ${n:-0} > 0 )) && break
  sleep 5
  waited=$((waited + 5))
done
echo "   login prompt after ${waited}s: $(tail -c +"$((up_t0 + 1))" "$log" 2>/dev/null | tr -d '\r' | grep -cE 'login:' || true)"

t0=$(wc -c < "$log")
echo "== request offset in the transcript: $t0 bytes"
if [[ ${CALL:-1} == 1 ]]; then
  # The action travels as the first line of the script the guest is handed: guest-run.sh sends a file
  # and runs it with no way to pass an argument, and a launcher would be a second file to keep in step.
  req=$out/$name-power-request.sh
  { printf 'set -- %q\n' "$journey"; cat "$here/power-in-guest.sh"; } > "$req"
  echo "== asking the guest through its session interface ($req)"
  # Measured from the offset taken above, not from after this call. The machine may well boot again -
  # or stop - while the console session is still being typed, and a window opened afterwards would
  # miss the very firmware banner that is the evidence.
  NAME="$name" LOGDIR="$out" timeout 300 "$here/guest-run.sh" "$req" 240 2>&1 | tail -30 || \
    echo "   the console run did not complete - expected once the machine obeyed the request"
else
  echo "== CALL=0: observing without asking, which is what the self-test does"
fi

observe_"$journey" "$log" "$t0" "$qpid" "${OBSERVE_WAIT:-420}" "$bootlog"
verdict=$POWER_VERDICT
evidence=("${POWER_EVIDENCE[@]}")

printf 'JOURNEY %-22s %s\n' "$journey" "$verdict"
for line in "${evidence[@]}"; do printf '    | %s\n' "$line"; done
echo "GATE_D_POWER_SUMMARY $journey=$verdict"
[[ $verdict == ok ]] && exit 0
[[ $verdict == blocked ]] && exit 3
exit 1
