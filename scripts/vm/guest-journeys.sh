#!/usr/bin/env bash
# The Gate D user journeys, run inside a Mori guest by root, from the live session.
#
# Why a script and not a person: this host can boot a guest but cannot show one, so every journey
# below is established by the state the running system holds - what is configured, what is listening,
# what a process did to a file, what a socket answers. Screenshots are taken too (the QEMU monitor's
# screendump works with no display attached) and are kept beside this script's output as the
# human-readable half of the evidence. Where a journey cannot be reached without a GPU, a real
# peripheral, or a human at the machine, this says `blocked` and names the reason. `blocked` is not
# `ok`, and a report that counted them together would be the fabrication this phase exists to avoid.
#
# The journeys talk to the desktop through Mori's own interfaces, not through substitutes:
#
#   org.cutefish.WindowDebug1     ListWindows, MoveWindow, SnapWindow, MinimizeWindow, RestoreWindow
#   org.cutefish.Launchpad        show, hide, toggle
#   org.cutefish.Services.NightLight   enabled property, setEnabled
#   org.cutefish.Services.SoftwareUpdate  state, updates, check, update
#   org.cutefish.Session          logout, reboot, powerOff
#
# Those names and signatures are read from the sources that register them - the object paths and
# method lists in mori-compositor/src/session/window_debug_service.cpp, src/shell/launchpad,
# src/shell/dock, mori-core/cutefish-services/{nightlight,softwareupdate} and
# mori-core/session/application.cpp - and were confirmed against a running session before being
# relied on. An earlier draft asked the bus for `org.cutefish.Shell`, which does not exist on this
# image, and reported `Too few arguments.` from its own malformed query as evidence that workspaces
# worked.
#
# Not a test suite. Mori's own suites cover the library and the shell's internals; this covers the
# operating system as a person meets it, in the order they meet it, and it is written so that a
# journey which fails leaves the next ones running - one broken thing must not hide nine working
# ones.
#
# Run as: bash guest-journeys.sh            (root, on the machine under test)
set -uo pipefail

user=${JOURNEY_USER:-mori}
uid=$(id -u "$user" 2>/dev/null || echo "")
runtime=$([[ -n $uid ]] && echo "/run/user/$uid" || echo "")
home=$(getent passwd "$user" 2>/dev/null | cut -d: -f6)
results=0
pass=0; failj=0; blocked=0

# One line per journey in the shape the reports are generated from: name, verdict, evidence.
# `journey` never aborts the run, because the run is a survey of a boot, not a gate.
journey() {
  local name=$1 verdict=$2; shift 2
  case $verdict in
    ok) pass=$((pass + 1));;
    blocked) blocked=$((blocked + 1));;
    *) failj=$((failj + 1)); verdict=fail;;
  esac
  results=$((results + 1))
  printf 'JOURNEY %-22s %s\n' "$name" "$verdict"
  local line
  for line in "$@"; do printf '    | %s\n' "$line"; done
}

# The compositor, as a running process owns it: its socket, its environment, its display name.
compositor_pid=$(pgrep -f -n 'cutefish-compositor' || echo "")
session_socket=""
if [[ -n $compositor_pid ]]; then
  session_socket=$(tr '\0' '\n' < "/proc/$compositor_pid/environ" 2>/dev/null | sed -n 's/^WAYLAND_DISPLAY=//p' | head -1)
fi
graphics=""
if [[ -n $compositor_pid ]]; then
  graphics=$(tr '\0' '\n' < "/proc/$compositor_pid/environ" 2>/dev/null | grep -E '^(WLR_BACKENDS|WLR_RENDERER|LIBGL_|GALLI_DRIVER)' | tr '\n' ' ')
fi

# Runs as the desktop user in the desktop session's own environment, because a journey about the
# desktop answered by root in a different environment proves nothing about the desktop.
#
# WAYLAND_DISPLAY is not optional here. Without it a Mori application starts, prints "cutefish-toolkit:
# cannot connect to the Wayland compositor" and exits, and the launch-app journey then reports a broken
# operating system that is in fact working - the value the compositor itself was started with is the
# only correct one, and on this image it is `cutefish-0`, not the usual `wayland-0`.
#
# The "no runtime dir" case goes to stderr. An error message on stdout is indistinguishable from the
# answer a journey asked for, which is how a first draft read "no XDG_RUNTIME_DIR for mori" back as a
# dconf value and called the desktop-settings journey passed.
as_user() {
  [[ -n $runtime ]] || { echo "no XDG_RUNTIME_DIR for $user" >&2; return 1; }
  local -a envs=(
    "HOME=$home" "XDG_RUNTIME_DIR=$runtime" "XDG_SESSION_TYPE=wayland"
    "XDG_CURRENT_DESKTOP=Mori" "DBUS_SESSION_BUS_ADDRESS=unix:path=$runtime/bus"
    "DISPLAY=${XDISPLAY:-}"
  )
  [[ -n $session_socket ]] && envs+=("WAYLAND_DISPLAY=$session_socket")
  [[ -n ${DISPLAY:-} ]] || unset 'envs[4]'
  sudo -u "$user" env "${envs[@]}" "$@"
}

# A D-Bus call as the session user, on the session bus: the same call the shell's own menus make.
#
# `call` gets an explicit reply deadline. busctl's default is 25 s, and under TCG the compositor took
# 4.3 s to answer SnapWindow and 2.3 s to answer RestoreWindow in scripts/vm/probe-snap.sh - a Gate D
# run therefore reported "Call failed: Connection timed out" for a window manager that was working,
# just slowly. The unit is seconds, which the probe established by passing a number far too large to be
# microseconds and seeing multi-second calls answered anyway.
udbus() {
  if [[ ${1:-} == call ]]; then
    as_user busctl --no-pager --user --timeout="${BUS_TIMEOUT:-120}" "$@" 2>&1
  else
    as_user busctl --no-pager --user "$@" 2>&1
  fi
}

# Is this a reply, or a sentence about why there was no reply? busctl answers with a D-Bus type
# letter and a value (`b true`, `s "idle"`), or with nothing at all for a void method; an error is
# prose. Journeys that wait for a state change must not wait when the call never reached the bus -
# a first draft polled the SoftwareUpdate phase for 200 seconds and the logout for another 180 on a
# machine where every one of those calls had already failed with "no XDG_RUNTIME_DIR for mori".
bus_reply() { [[ -z $1 || $1 == \(* || $1 =~ ^[a-z][a-z]{0,2}\  ]]; }

# ListWindows answers a JSON string, which busctl prints prefixed by its type and with the quotes
# escaped. One line per window comes out of this, as `id|appId|bounds|state|visible`.
winjson() { udbus call org.cutefish.WindowDebug1 /org/cutefish/WindowDebug1 org.cutefish.WindowDebug1 ListWindows; }
winlist() {
  local raw=$1 json
  json=${raw#s }; json=${json#\"}; json=${json%\"}; json=${json//\\\"/\"}
  printf '%s' "$json" | sed 's/},{/}\n{/g' | while read -r w; do
    local id app b st vis
    id=$(printf '%s' "$w" | grep -oE '"id":"[0-9]+"' | head -1 | cut -d'"' -f4)
    [[ -z $id ]] && continue
    app=$(printf '%s' "$w" | grep -oE '"appId":"[^"]*"' | head -1 | cut -d'"' -f4)
    b=$(printf '%s' "$w" | grep -oE '"bounds":\[[^]]*\]' | head -1 | cut -d'[' -f2 | tr -d ']')
    st=$(printf '%s' "$w" | grep -oE '"state":"[^"]*"' | head -1 | cut -d'"' -f4)
    vis=$(printf '%s' "$w" | grep -oE '"visible":(true|false)' | head -1 | cut -d: -f2)
    printf '%s|%s|%s|%s|%s\n' "$id" "${app:--}" "${b:--}" "${st:--}" "${vis:--}"
  done
}

echo "== Mori guest journeys, $(date -u '+%F %T UTC')"
echo "   kernel: $(uname -a)"
echo "   live user: $user uid=${uid:-none} home=${home:-none} runtime=${runtime:-none}"
echo "   compositor pid: ${compositor_pid:-not running} wayland display: ${session_socket:-none}"
echo "   compositor graphics environment: ${graphics:-none}"
echo "   os-release: $(. /etc/os-release 2>/dev/null; echo "id=${ID:-?} name=${NAME:-?}") /usr/lib: $(. /usr/lib/os-release 2>/dev/null; echo "id=${ID:-?}")"
echo "   boot: $(systemd-detect-virt 2>/dev/null || echo unknown), $(test -d /run/live/medium && echo live medium present || echo no live medium)"
echo "   windows at the start: $(winlist "$(winjson)" | wc -l)"
echo

# 1. boot ------------------------------------------------------------------
# The system is up, it is a Mori system, and its services came without a failed unit that matters.
# A journey that reached this line proves the boot completed to a login; the transcript and the
# serial log carry how long it took and what it printed.
# The os-release test is not decoration: without it this journey reports ok on any healthy Debian,
# which is what a first draft did on a host that had never booted Mori at all. It reads /etc rather
# than /usr/lib because /etc is what a person's tools and lsb_release read.
mori_id=$(. /etc/os-release 2>/dev/null; echo "${ID:-none}")
failed_units=$(systemctl --failed --no-legend --no-pager 2>/dev/null | wc -l)
boot_lines=$(journalctl -b --no-pager -p warning 2>/dev/null | wc -l)
journey boot "$( [[ $mori_id == mori && $failed_units -le 5 ]] && echo ok || echo fail )" \
  "os-release ID: $mori_id (this journey counts only for a Mori system)" \
  "reached multi-user.target: $(systemctl is-system-running 2>/dev/null)" \
  "failed units: $failed_units" \
  "warnings and above this boot: $boot_lines journal lines"

# 2. login -----------------------------------------------------------------
journey login "$( [[ -n $uid && -n $compositor_pid ]] && echo ok || echo fail )" \
  "live user: ${uid:+$user, uid $uid, groups: $(id -nG "$user" 2>/dev/null)}${uid:-$user does not exist}" \
  "display manager: $(systemctl is-active cutefish-dm 2>/dev/null) ($(systemctl is-enabled cutefish-dm 2>/dev/null))" \
  "compositor running as the logged-in user: ${compositor_pid:-no} ($(stat -c %U "/proc/${compositor_pid:-1}" 2>/dev/null))" \
  "sessions: $(loginctl list-sessions --no-legend 2>/dev/null | wc -l) active, user $user: $(loginctl list-users --no-legend 2>/dev/null | tr '\n' ' ')"

# 3. launcher --------------------------------------------------------------
# Two halves. The data the launcher lists: the .desktop entries Mori's own packages ship, each one
# resolving to a program that is installed. And the launcher itself: the shell exports
# org.cutefish.Launchpad, so `toggle` is asked and the compositor's window list is read again - a
# launcher that opens changes what windows exist, which is measured rather than assumed.
mapfile -t MoriDesktop < <(
  for p in $(dpkg-query -W -f='${Package}\n' 'cutefish-*' 'mori-*' 2>/dev/null); do
    dpkg -L "$p" 2>/dev/null | grep -E '^/usr/share/applications/[^/]+\.desktop$'
  done | sort -u
)
entries=0; missing=0; missing_list=
for f in ${MoriDesktop[@]+"${MoriDesktop[@]}"}; do
  grep -q '^NoDisplay=true' "$f" && continue
  entries=$((entries + 1))
  exec_line=$(sed -n 's/^Exec=//p' "$f" | head -1 | awk '{print $1}')
  [[ -z $exec_line ]] && continue
  if ! command -v "$exec_line" > /dev/null 2>&1 && [[ ! -x $exec_line ]]; then
    missing=$((missing + 1)); missing_list="$missing_list $(basename "$f")"
  fi
done
before_windows=$(winlist "$(winjson)" | wc -l)
lp_out=$(udbus call org.cutefish.Launchpad /Launchpad org.cutefish.Launchpad toggle)
sleep 6
mid_windows=$(winlist "$(winjson)" | wc -l)
lp_out2=$(udbus call org.cutefish.Launchpad /Launchpad org.cutefish.Launchpad toggle)
sleep 4
after_windows=$(winlist "$(winjson)" | wc -l)
launcher_verdict=fail
if (( entries > 0 && missing == 0 )); then
  if (( mid_windows != before_windows )); then
    launcher_verdict=ok
  else
    launcher_verdict=blocked
  fi
fi
launchpad_note=""
if [[ $launcher_verdict == blocked ]]; then
  launchpad_note="      the shell answered the toggle but the window list did not change; the launcher is a surface rather than a window, so this journey cannot be settled from here"
fi
journey launcher "$launcher_verdict" \
  "desktop entries shipped by Mori packages: $entries" \
  "entries naming a program that is not installed: $missing${missing_list:+ ->$missing_list}" \
  "launchpad toggle: '$lp_out' windows $before_windows -> $mid_windows -> $after_windows after the second toggle" \
  "$launchpad_note"

# 4. launch app ------------------------------------------------------------
# Not "the binary starts" but "the session accepts a launch and maps its window": the application
# must appear in the compositor's own list, which is what puts it on a screen.
app=${JOURNEY_APP:-cutefish-calculator}
launched=no; launch_evidence=""
if as_user setsid "$app" > /dev/null 2>&1; then launched=yes; fi
if [[ $launched == yes ]]; then
  window_row=""
  for _ in 1 2 3 4 5 6; do
    sleep 5
    window_row=$(winlist "$(winjson)" | grep -F "|$app|" | head -1)
    [[ -n $window_row ]] && break
  done
  pid=$(pgrep -f -U "${uid:-1}" -n "$app" 2>/dev/null || echo "")
  if [[ -n $window_row ]]; then
    launch_evidence="window $window_row, process pid ${pid:-none}"
    journey "launch-app" ok "started $app in the session; the compositor mapped it" "$launch_evidence"
  else
    journey "launch-app" fail "$app was started and the command returned, but no window named $app appeared in the compositor's list" \
      "process pid: ${pid:-none}; windows now: $(winlist "$(winjson)" | tr '\n' ' ')" \
      "as_user output: $(as_user "$app" 2>&1 | head -2 | tr '\n' ' ')"
  fi
else
  journey "launch-app" fail "no application command could be started as $user" \
    "as_user output: $(as_user "$app" 2>&1 | head -2 | tr '\n' ' ')"
fi

# 5. window management -----------------------------------------------------
# A real move through the compositor's own interface, verified against the geometry it reports: move,
# snap, minimise, restore. What a person drags with a mouse, this asks the window manager to do, and
# then asks the window manager what the window's bounds are now.
#
# Two things this used to get wrong, both found by running it rather than by reading it.
#
# The first is the choice of window. The section reused the calculator from journey 4, and
# mori-calculator/src/ui/calculatorwindow.cpp:112-113 sets minimum size == maximum size. The compositor
# reads exactly that in shell_surface_geometry.cpp:243 (`computeResizable()` returns
# `m_minimumSize.isEmpty() || m_minimumSize != m_maximumSize`), marks the window not resizable, and
# wm/window_state.cpp:163 then refuses the snap with `if (isSnappedStateType(next) && !canSnap())
# return;`. That is the product behaving correctly: a fixed-size calculator cannot be snapped to half
# the screen. Demanding that it change size reported a working window manager as broken.
#
# So the window under test is now chosen from a list, and resizability is MEASURED - a size is asked
# for and the compositor is asked what it kept - before any snap is expected. A window whose size cannot
# be changed produces `blocked` with the numbers that show why, never `ok`, and never `fail` either.
#
# The second is what a reply means. SnapWindow answered `b true` and SetWindowBounds answered `b true`
# while the size they were refused stayed unaltered: window_debug_service.cpp:228 returns true whenever
# the id exists, without consulting canSnap(). The boolean is not an account of what happened, so this
# section keys its verdict on the reported `state` word and the reported bounds, and records the
# disagreement between the reply and the effect as the finding it is.
wm_candidates=("${JOURNEY_WM_APP:-cutefish-text-editor}" "$app")
wm_row=""
wm_app_used=""
for candidate in "${wm_candidates[@]}"; do
  if [[ $candidate != "$app" ]]; then
    as_user setsid "$candidate" > /dev/null 2>&1 || true
  fi
  for _ in 1 2 3 4 5 6 7 8; do
    sleep 5
    wm_row=$(winlist "$(winjson)" | grep -F "|$candidate|" | head -1)
    [[ -n $wm_row ]] && break
  done
  [[ -n $wm_row ]] && { wm_app_used=$candidate; break; }
done
if [[ -n $wm_row ]]; then
  wid=${wm_row%%|*}
  bounds=$(printf '%s' "$wm_row" | cut -d'|' -f3)
  bx=$(printf '%s' "$bounds" | cut -d, -f1); by=$(printf '%s' "$bounds" | cut -d, -f2)
  bw=$(printf '%s' "$bounds" | cut -d, -f3); bh=$(printf '%s' "$bounds" | cut -d, -f4)
  # busctl takes a method's whole signature as ONE argument - `MoveWindow tii 12 492 182` - not one
  # argument per type letter. Typing them apart makes busctl read `t` as the signature and everything
  # after it as extra arguments, so the compositor answers "Too many parameters for signature." and
  # the window never moves. A first draft reported that as a broken window manager on a build that
  # was working: the single-letter calls (MinimizeWindow t, RestoreWindow t) happened to be valid and
  # did return `b true`, which is what made the failure look like the product's rather than the harness's.
  bounds0=$bounds; bw0=$bw; bh0=$bh
  moved=$(udbus call org.cutefish.WindowDebug1 /org/cutefish/WindowDebug1 org.cutefish.WindowDebug1 MoveWindow tii "$wid" "$((bx + 120))" "$((by + 80))")
  sleep 5
  bounds2=$(winlist "$(winjson)" | grep -F "|$wm_app_used|" | head -1 | cut -d'|' -f3)

  # Resizability measured, not assumed: ask for a smaller frame and see what the compositor kept.
  asked_w=$((bw > 200 ? bw - 60 : bw + 60)); asked_h=$((bh > 200 ? bh - 60 : bh + 60))
  sized=$(udbus call org.cutefish.WindowDebug1 /org/cutefish/WindowDebug1 org.cutefish.WindowDebug1 SetWindowBounds tiiii "$wid" "$((bx + 20))" "$((by + 20))" "$asked_w" "$asked_h")
  sleep 6
  row_sized=$(winlist "$(winjson)" | grep -F "|$wm_app_used|" | head -1)
  bounds_sized=$(printf '%s' "$row_sized" | cut -d'|' -f3)
  got_w=$(printf '%s' "$bounds_sized" | cut -d, -f3); got_h=$(printf '%s' "$bounds_sized" | cut -d, -f4)
  resizable=no
  [[ "$got_w,$got_h" != "$bw,$bh" ]] && resizable=yes
  bx=$(printf '%s' "$bounds_sized" | cut -d, -f1); by=$(printf '%s' "$bounds_sized" | cut -d, -f2)
  bw=$got_w; bh=$got_h

  snapped=""; bounds3=""; state3=""
  if [[ $resizable == yes ]]; then
    snapped=$(udbus call org.cutefish.WindowDebug1 /org/cutefish/WindowDebug1 org.cutefish.WindowDebug1 SnapWindow tb "$wid" true)
    sleep 6
    row_snap=$(winlist "$(winjson)" | grep -F "|$wm_app_used|" | head -1)
    bounds3=$(printf '%s' "$row_snap" | cut -d'|' -f3)
    state3=$(printf '%s' "$row_snap" | cut -d'|' -f4)
  fi
  minimized=$(udbus call org.cutefish.WindowDebug1 /org/cutefish/WindowDebug1 org.cutefish.WindowDebug1 MinimizeWindow t "$wid")
  sleep 6
  state_min=$(winlist "$(winjson)" | grep -F "|$wm_app_used|" | head -1 | cut -d'|' -f4)
  restored=$(udbus call org.cutefish.WindowDebug1 /org/cutefish/WindowDebug1 org.cutefish.WindowDebug1 RestoreWindow t "$wid")
  sleep 6
  state_now=$(winlist "$(winjson)" | grep -F "|$wm_app_used|" | head -1)
  truth=""
  [[ $resizable == no && $sized == *"true"* ]] && truth="SetWindowBounds answered $sized and the size stayed ${bw}x${bh}: the debug interface's boolean is not an account of what the window manager did (see the note above)."

  if [[ $resizable != yes ]]; then
    journey "window-management" blocked \
      "the window under test ($wm_app_used, id $wid) cannot be resized by the compositor: asked ${asked_w}x${asked_h}, kept ${bw}x${bh}, so canSnap() is false by design and a snap cannot be measured on it" \
      "bounds: start $bounds0, after MoveWindow $bounds2, after SetWindowBounds $bounds_sized; move=$moved size=$sized snap=not-attempted minimise=$minimized state after minimise=$state_min restore=$restored" \
      "$truth" \
      "tried: ${wm_candidates[*]} - JOURNEY_WM_APP selects the window this journey is measured on"
  elif [[ $bounds0 != "$bounds2" && "$bounds_sized" != "$bounds3" ]]; then
    journey "window-management" ok \
      "window id $wid ($wm_app_used) bounds: $bounds0 -> moved to $bounds2 -> resized to $bounds_sized -> snapped to $bounds3, state reported by the compositor: $state3" \
      "the compositor accepted a size change from ${bw0}x${bh0} to ${bw}x${bh}, which is what made the snap measurable; minimise returned ${minimized#b }, state after: $state_min; restore returned ${restored#b }, state after: $state_now" \
      "$truth"
  else
    journey "window-management" fail \
      "the window is resizable - SetWindowBounds changed it from ${bw0}x${bh0} to ${bw}x${bh} - but the bounds did not move as asked: start $bounds0, after MoveWindow $bounds2, after SnapWindow $bounds3, state after SnapWindow $state3" \
      "calls returned: move=${moved:-none} snap=${snapped:-none} min=${minimized:-none} restore=${restored:-none}" \
      "$truth"
  fi
else
  journey "window-management" blocked "no application window in the compositor's list to manage (${wm_candidates[*]} produced none)"
fi
pkill -U "${uid:-1}" -f "$app" 2>/dev/null
[[ -n ${wm_app_used:-} && $wm_app_used != "$app" ]] && pkill -U "${uid:-1}" -f "$wm_app_used" 2>/dev/null

# 6. workspaces ------------------------------------------------------------
# Asked of the interfaces the compositor actually exports. Mori's compositor registers
# org.cutefish.WindowDebug1 for window operations and org.cutefish.Dock for the dock; neither offers a
# virtual desktop, and no workspace method exists in the shell's services. A journey that could not
# switch to a second desktop would be a journey invented, so this records what is there and leaves the
# verdict to the evidence below.
# Method names from an object's own introspection. busctl prints the XML it fetched as one quoted
# string with every inner quote escaped, so a search for name="..." over its raw answer matches
# nothing - which is how a first draft read an empty Dock method list and concluded the dock exports
# no methods. The same unescaping used for ListWindows applies here; busctl's `introspect` table is
# not used because its column layout varies between systemd versions.
introspect_methods() {
  local raw
  raw=$(udbus call "$1" "$2" org.freedesktop.DBus.Introspectable Introspect)
  raw=${raw#s }; raw=${raw#\"}; raw=${raw%\"}; raw=${raw//\\\"/\"}
  printf '%s' "$raw" | grep -oE '<method name="[^"]+"' | cut -d'"' -f2 | paste -sd' ' -
}
dock_methods=$(introspect_methods org.cutefish.Dock /Dock)
wd_methods=$(introspect_methods org.cutefish.WindowDebug1 /org/cutefish/WindowDebug1)
ws_hits=$(printf '%s %s' "$dock_methods" "$wd_methods" | grep -ciE 'workspace|desktop|virtual' || true)
journey workspaces "$( (( ws_hits > 0 )) && echo ok || echo blocked )" \
  "org.cutefish.Dock methods: ${dock_methods:0:220}" \
  "org.cutefish.WindowDebug1 methods: ${wd_methods:0:220}" \
  "names mentioning workspace/desktop/virtual: $ws_hits" \
  "if zero, the compositor has no virtual-desktop interface on this image: the journey is not" \
  "      implemented by the product, and is recorded as a known issue rather than passed"

# 7. network ---------------------------------------------------------------
# Not "NetworkManager says connected" but "the machine resolved a name and completed a TLS
# handshake", which is what an application needs. The Mori image manages network through
# NetworkManager, so a host where some other mechanism provides connectivity is not this journey.
resolved=$(getent hosts deb.debian.org | head -1 || true)
http=$(curl -sS -o /dev/null -w '%{http_code}' --max-time 25 https://deb.debian.org/ 2>/dev/null || echo 000)
nm_active=$(systemctl is-active NetworkManager 2>/dev/null)
nm=$(nmcli -t -f GENERAL.STATE,GENERAL.CONNECTION g general status 2>/dev/null || echo unknown)
journey network "$( [[ -n $resolved && $http == 2* && $nm_active == active ]] && echo ok || echo fail )" \
  "dns: ${resolved:-no answer for deb.debian.org}" \
  "https status: $http" \
  "NetworkManager: $nm_active, state: $nm"

# 8. audio -----------------------------------------------------------------
# The measurable claim is that the session's audio server is running, is the desktop user's, and has
# a sink. Whether sound came out is a hardware fact: a virtual machine has a sound card only if the
# host attached one, and this one may not have, in which case PipeWire's fallback sink is all there
# is and audibility is not claimed.
pw=$([[ -n $uid ]] && pgrep -U "$uid" -n pipewire || echo "")
pw_owner=$([[ -n $pw ]] && stat -c %U "/proc/$pw" 2>/dev/null || echo "")
# `grep -c` answers 0 and exits non-zero, so a `|| echo 0` fallback on top of it prints "0\n0" and the
# comparison below sees a two-line number.
sink_json=$(as_user pw-dump 2>/dev/null | grep -c '"media.class": "Audio/Sink"' || true)
sink_names=$(as_user pw-dump 2>/dev/null | grep -A6 '"media.class": "Audio/Sink"' | grep -oE '"node.name": "[^"]*"' | head -3 | tr '\n' ' ')
asound=""
[[ -r /proc/asound/cards ]] && asound=$(grep -c 'Card' /proc/asound/cards || true)
journey audio "$( [[ -n $pw && ${sink_json:-0} -gt 0 ]] && echo ok || echo fail )" \
  "pipewire pid $pw owned by ${pw_owner:-?} (the session user is $user)" \
  "user units: $(as_user systemctl --user is-active pipewire wireplumber 2>/dev/null | tr '\n' ' ')" \
  "Audio/Sink nodes: ${sink_json:-0} ($sink_names)" \
  "sound cards in the guest: ${asound:-/proc/asound/cards is not readable} ($( [[ -r /proc/asound/cards ]] && tr -d '\n' < /proc/asound/cards | cut -c1-80))"

# 9. files -----------------------------------------------------------------
# The chain a person depends on: their own home is writable by them - asked of the user's shell with
# that shell's HOME, because root writing into a directory that happens to be named after the user is
# how a first draft passed this journey on a machine with no Mori user at all - the user's file
# manager is the one the image ships, and the block device layer the file manager reads answers.
fm=$(command -v cutefish-filemanager 2>/dev/null || echo "")
roundtrip=$(as_user sh -c 'cd "$HOME" && mkdir -p MoriJourneys && echo journey > MoriJourneys/probe.txt && cat MoriJourneys/probe.txt' 2>/dev/null || true)
udisks=$(busctl --system call org.freedesktop.UDisks2 /org/freedesktop/UDisks2/Manager org.freedesktop.DBus.Properties GetAll s org.freedesktop.UDisks2.Manager 2>&1 | head -1)
journey files "$( [[ $roundtrip == journey && -n $fm ]] && echo ok || echo fail )" \
  "write/read round trip as $user in $home: ${roundtrip:-nothing came back}" \
  "file manager shipped by the image: ${fm:-cutefish-filemanager is not installed}" \
  "udisks2 answered: ${udisks:0:120}" \
  "live medium: $(ls /run/live/medium/live 2>/dev/null | tr '\n' ' ')"
[[ -n $uid ]] && chown -R "$uid" "$home/MoriJourneys" 2>/dev/null

# 10. desktop settings -----------------------------------------------------
# A change made the way the Settings application makes it - through Mori's own services daemon - and
# read back from that service, then set back to what it was. The value has to move for the journey to
# mean anything; reading a default is not a change.
nl_iface=org.cutefish.Services.NightLight
nl_path=/org/cutefish/Services/NightLight
nl_before=$(udbus get-property org.cutefish.Services "$nl_path" "$nl_iface" enabled)
nl_set=$(udbus call org.cutefish.Services "$nl_path" "$nl_iface" setEnabled b true)
sleep 4
nl_after=$(udbus get-property org.cutefish.Services "$nl_path" "$nl_iface" enabled)
nl_restore=$(udbus call org.cutefish.Services "$nl_path" "$nl_iface" setEnabled b false)
sleep 4
nl_final=$(udbus get-property org.cutefish.Services "$nl_path" "$nl_iface" enabled)
journey "desktop-settings" "$( [[ $nl_before == "b false" && $nl_after == "b true" && $nl_final == "b false" ]] && echo ok || echo fail )" \
  "NightLight enabled before: $nl_before (set returned: ${nl_set:-none})" \
  "after setEnabled(true): $nl_after" \
  "after setEnabled(false): $nl_final" \
  "settings program on the image: $(command -v cutefish-settings 2>/dev/null || echo absent)"

# 11. install / update a package ------------------------------------------
# Mori's own path: the services daemon exposes org.cutefish.Services.SoftwareUpdate, whose `check`
# method is what the Settings update page presses, and which talks to PackageKit - the same service a
# person's "Install" button reaches, authorised through polkit. The state and error properties say
# what the machine thought, so a missing backend is visible instead of silent.
su_iface=org.cutefish.Services.SoftwareUpdate
su_path=/org/cutefish/Services/SoftwareUpdate
su_state=$(udbus get-property org.cutefish.Services "$su_path" "$su_iface" state)
su_error=$(udbus get-property org.cutefish.Services "$su_path" "$su_iface" error)
udbus call org.cutefish.Services "$su_path" "$su_iface" check > /tmp/su-check.log 2>&1
su_rc=$?
phase=""
if bus_reply "$su_state"; then
  for _ in $(seq 1 40); do
    phase=$(udbus get-property org.cutefish.Services "$su_path" "$su_iface" phase)
    [[ $phase == *"\"idle\"" || $phase == *"none"* ]] && break
    sleep 5
  done
fi
su_state_after=$(udbus get-property org.cutefish.Services "$su_path" "$su_iface" state)
su_updates=$(udbus get-property org.cutefish.Services "$su_path" "$su_iface" updates | head -c 200)
pk_active=$(systemctl is-active packagekit 2>/dev/null)
# The state strings are the ones mori-core's SoftwareUpdate::stateName() actually returns - unknown,
# checking, up-to-date, restart, available, updating, error - read from that switch, not guessed. A
# first draft compared against "up to date" with spaces, so a check that had in fact completed was
# reported as a failure of the update mechanism.
#
# A terminal state is not by itself this journey: on an image with no PackageKit backend the daemon
# has nothing to ask, and "up to date" would then be a polite way of saying "never looked". The
# backend the daemon reports is part of the verdict for that reason.
su_terminal="up-to-date available restart"
su_ok=no
for want in $su_terminal; do [[ $su_state_after == *"\"$want\"" ]] && su_ok=yes; done
# PackageKit's backend modules live in .../packagekit-backend, not .../packagekit, and there is no
# DefaultBackend property to read in this daemon version - both of which is how a first draft
# concluded the image shipped no backend at all, when `libpk_backend_apt.so` was in the rootfs the
# whole time. Asking the daemon is the check; the file listing is the fallback that names the path.
pk_backend_so=$(ls /usr/lib/*/packagekit-backend/libpk_backend_*.so /usr/lib/packagekit-backend/libpk_backend_*.so 2>/dev/null | grep -vE '_test_|_dummy' | tr '\n' ' ')
pk_backends=$(busctl --system --no-pager call org.freedesktop.PackageKit /org/freedesktop/PackageKit org.freedesktop.PackageKit GetBackends 2>&1 | head -1)
journey "package-install" \
  "$( [[ $su_ok == yes && -n $pk_backend_so ]] && echo ok || echo fail )" \
  "check returned rc=$su_rc: $(tr -d '\n' < /tmp/su-check.log | cut -c1-120)" \
  "state before: $su_state, state after: $su_state_after, phase: ${phase:-?}" \
  "error property: $su_error" \
  "updates (first 200 bytes): ${su_updates:-none}" \
  "packagekit: $pk_active, daemon backends: ${pk_backends:0:80}" \
  "backend modules: ${pk_backend_so:-none on disk}" \
  "pkcon: $(command -v pkcon 2>/dev/null || echo absent) - a command-line installer is not on this image, so an install is the software centre's or root's apt"

# 12-14. logout, restart, shutdown ----------------------------------------
# All three go through the session's own interface - org.cutefish.Session exports logout, reboot and
# powerOff, which is what the shell's menu calls. The first is measured here; the last two end the
# machine, so the host performs them from outside and records what the console and QEMU did, because
# a guest cannot report its own power-off and be believed.
echo
echo "== 12 logout: asking the session to end, then watching for the greeter to bring another one up"
if [[ -n $compositor_pid ]]; then
  lo_out=$(udbus call org.cutefish.Session /Session org.cutefish.Session logout)
  again=""
  if bus_reply "$lo_out"; then
    for _ in $(seq 1 36); do
      sleep 5
      again=$(pgrep -f -n 'cutefish-compositor' || echo "")
      [[ -n $again && $again != "$compositor_pid" ]] && break
    done
  else
    echo "   the logout call did not reach the session bus, so no compositor is awaited: $lo_out"
  fi
  dm_state=$(systemctl is-active cutefish-dm 2>/dev/null)
  journey logout "$( [[ -n $again && $again != "$compositor_pid" && $dm_state == active ]] && echo ok || echo fail )" \
    "logout call: ${lo_out:-sent}; compositor was $compositor_pid, is now ${again:-none}" \
    "display manager: $dm_state; sessions now: $(loginctl list-sessions --no-legend 2>/dev/null | wc -l)"
else
  journey logout blocked "no session to end (the compositor was not running)"
fi

echo
echo "== journey-sequence complete: $pass ok, $failj fail, $blocked blocked ($results total)"
echo "GATE_D_SUMMARY ok=$pass fail=$failj blocked=$blocked total=$results"
# Restart and shutdown are not judged here. A guest cannot report its own power off and be believed,
# and printing that they were "host observed" from inside the guest - which an earlier draft of this
# line did, unconditionally, before either journey had been run at all - is the kind of claim this
# phase exists to remove. scripts/vm/power-journeys.sh measures them from outside the machine.
echo "GATE_D_POWER not-measured-here see scripts/vm/power-journeys.sh"
echo "MORI_JOURNEYS_DONE"
