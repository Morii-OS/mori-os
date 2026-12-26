#!/usr/bin/env bash
# Measures what the compositor actually knows about the window the snap journey touched.
#
# The Gate D run on image 2 reported window-management as a failure: MoveWindow moved the calculator,
# SnapWindow answered `b true`, and the bounds did not change; RestoreWindow then timed out. `b true`
# with no effect is either a product defect or a precondition the harness never measured, and the two
# cannot be told apart from the reply alone. So this reads back the compositor's own inputs to its own
# decision, from window_debug_service.cpp and wm/window_state.cpp:
#
#   wm::WindowState::canSnap()  = isResizable() && canSnapSize(minimumOuterSize, workArea)
#   wm::canSnapSize()           = !workArea.isEmpty()
#                                 && min.width() <= workArea.width() / 2
#                                 && min.height() <= workArea.height()
#
# ListWindows reports bounds, contentBounds, clientExteriorInsets and - the important one - `state`,
# which is the compositor's own word for whether the snap was entered. OutputStats reports the screen.
# Nothing here is inferred from a return value.
#
# Run inside the guest as root, from the live session, via scripts/vm/guest-run.sh.
set -uo pipefail

user=${JOURNEY_USER:-mori}
uid=$(id -u "$user" 2>/dev/null || echo "")
runtime="/run/user/$uid"
app=${JOURNEY_APP:-cutefish-calculator}
svc=org.cutefish.WindowDebug1
path=/org/cutefish/WindowDebug1
iface=org.cutefish.WindowDebug1

say() { printf '%s\n' "$*"; }
# The compositor's own display name, read from its process environment. This is not decoration: with no
# WAYLAND_DISPLAY an application starts, prints "cannot connect to the Wayland compositor" and exits,
# and a probe then reports a missing window on a desktop that is working. On this image the name is
# `cutefish-0`, not `wayland-0`, and a session that has restarted since does not necessarily keep it.
compositor_pid=$(pgrep -f -n 'cutefish-compositor' || echo "")
session_socket=""
[[ -n $compositor_pid ]] && session_socket=$(tr '\0' '\n' < "/proc/$compositor_pid/environ" 2>/dev/null | sed -n 's/^WAYLAND_DISPLAY=//p' | head -1)
home=$(getent passwd "$user" 2>/dev/null | cut -d: -f6)
say "== snap probe, $(date -u '+%F %T UTC'), user $user uid ${uid:-none}"
say "compositor pid ${compositor_pid:-none}, WAYLAND_DISPLAY from its environ: ${session_socket:-none}"
say "sockets in $runtime: $(ls "$runtime" 2>/dev/null | tr '\n' ' ')"
say "session bus: $([[ -S $runtime/bus ]] && echo present || echo ABSENT)"
as_user() {
  [[ -n $runtime ]] || { echo "no XDG_RUNTIME_DIR for $user" >&2; return 1; }
  local -a envs=("HOME=$home" "XDG_RUNTIME_DIR=$runtime" "XDG_SESSION_TYPE=wayland"
                 "XDG_CURRENT_DESKTOP=Mori" "DBUS_SESSION_BUS_ADDRESS=unix:path=$runtime/bus")
  [[ -n $session_socket ]] && envs+=("WAYLAND_DISPLAY=$session_socket")
  sudo -u "$user" env "${envs[@]}" "$@"
}
# busctl's own reply deadline rather than the 25 s default: the journey this probe serves lost its
# restore call to a timeout, so the first thing to establish is whether the compositor answers when
# given longer, and how long it actually took.
call() { as_user timeout "${CALL_TIMEOUT:-90}" busctl --no-pager --user --timeout="${BUS_TIMEOUT:-60000}" call "$svc" "$path" "$iface" "$@" 2>&1; }
rawjson() { local raw; raw=$(call "$1" "${2:-}"); raw=${raw#s }; raw=${raw#\"}; raw=${raw%\"}; raw=${raw//\\\"/\"}; printf '%s' "$raw"; }

# One window, five fields the compositor itself reported: state, bounds, contentBounds,
# clientExteriorInsets, visible. Same shape as the journeys' winlist, so a value here can be compared
# against a value there.
winrow() { # json id
  printf '%s' "$1" | sed 's/},{/}\n{/g' | while read -r w; do
    local id st b c e vis role
    id=$(printf '%s' "$w" | grep -oE '"id":"[0-9]+"' | head -1 | cut -d'"' -f4)
    [[ -n $id && $id == "$2" ]] || continue
    st=$(printf '%s' "$w" | grep -oE '"state":"[^"]*"' | head -1 | cut -d'"' -f4)
    role=$(printf '%s' "$w" | grep -oE '"role":"[^"]*"' | head -1 | cut -d'"' -f4)
    b=$(printf '%s' "$w" | grep -oE '"bounds":\[[^]]*\]' | head -1 | cut -d'[' -f2 | tr -d ']')
    c=$(printf '%s' "$w" | grep -oE '"contentBounds":\[[^]]*\]' | head -1 | cut -d'[' -f2 | tr -d ']')
    e=$(printf '%s' "$w" | grep -oE '"clientExteriorInsets":\[[^]]*\]' | head -1 | cut -d'[' -f2 | tr -d ']')
    vis=$(printf '%s' "$w" | grep -oE '"visible":(true|false)' | head -1 | cut -d: -f2)
    printf '%s|%s|%s|%s|%s|%s\n' "${st:--}" "${b:--}" "${c:--}" "${e:--}" "${vis:--}" "${role:--}"
  done
}

findid() { # json appId -> the compositor's own id for that window
  printf '%s' "$1" | sed 's/},{/}\n{/g' | while read -r w; do
    a=$(printf '%s' "$w" | grep -oE '"appId":"[^"]*"' | head -1 | cut -d'"' -f4)
    [[ $a == "$2" ]] || continue
    printf '%s' "$w" | grep -oE '"id":"[0-9]+"' | head -1 | cut -d'"' -f4
  done
}

as_user setsid "$app" >/dev/null 2>&1 || say "the app command returned non-zero"
# A session that has just come back from a logout is still settling, and under TCG an application's
# first window can take the better part of a minute to be mapped. Waiting a fixed eight seconds is how
# a probe ends up reporting that the app is missing.
for attempt in 1 2 3 4 5 6 7 8 9 10 11 12; do
  sleep 5
  raw=$(rawjson ListWindows)
  wid=$(findid "$raw" "$app" | head -1)
  [[ -n $wid ]] && break
done
say "ListWindows bytes: ${#raw}, window found after $attempt attempts"
say "running $app processes: $(pgrep -U "${uid:-1}" -a -f "$app" | tr '\n' ';' || echo none)"
[[ -n $wid ]] || { say "PROBE_NO_WINDOW - $app is not in the compositor's list"; say "apps: $(printf '%s' "$raw" | grep -oE '"appId":"[^"]*"' | tr '\n' ' ')"; exit 0; }
say "window under test: id $wid ($app)"
say "  before:            $(winrow "$raw" "$wid")"

say "--- OutputStats (the screen the work area comes from)"
call OutputStats "" | head -c 1500
say ""

say "--- SnapWindow($wid, primary=true)"
t0=$(date +%s%N)
reply=$(call SnapWindow tb "$wid" true)
say "  reply: $reply  in $(( ($(date +%s%N) - t0) / 1000000 ))ms"
sleep 6
say "  after:             $(winrow "$(rawjson ListWindows)" "$wid")"

say "--- MinimizeWindow($wid)"
t0=$(date +%s%N)
reply=$(call MinimizeWindow t "$wid")
say "  reply: $reply  in $(( ($(date +%s%N) - t0) / 1000000 ))ms"
sleep 6
say "  after:             $(winrow "$(rawjson ListWindows)" "$wid")"

say "--- RestoreWindow($wid)  [the call that timed out in the Gate D run]"
t0=$(date +%s%N)
reply=$(call RestoreWindow t "$wid")
took=$(( ($(date +%s%N) - t0) / 1000000 ))
say "  reply: $reply  in ${took}ms"
sleep 6
say "  after:             $(winrow "$(rawjson ListWindows)" "$wid")"

# SetWindowBounds is on the same interface. If a size the compositor is asked for is refused, that is
# the resizable/min-size half of canSnap() measured rather than assumed; if it is accepted, the snap is
# retried at a size that can only fail on the work-area test.
say "--- SetWindowBounds($wid, 220,150, 360,300) - is this window resizable at all?"
reply=$(call SetWindowBounds tiiii "$wid" 220 150 360 300)
say "  reply: $reply"
sleep 6
say "  after:             $(winrow "$(rawjson ListWindows)" "$wid")"
say "--- SnapWindow again at that size"
reply=$(call SnapWindow tb "$wid" true)
say "  reply: $reply"
sleep 6
say "  after:             $(winrow "$(rawjson ListWindows)" "$wid")"
say "--- and the window list to keep the arithmetic checkable:"
rawjson ListWindows | sed 's/},{/}\n{/g' | grep -E '"appId"' | cut -c1-200
pkill -U "${uid:-1}" -f "$app" 2>/dev/null
say "PROBE_DONE"
