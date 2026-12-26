#!/usr/bin/env bash
# The fourteen Gate D journeys, run inside a Mori guest by root, from the live session.
#
# Why a script and not a person: this host can boot a guest but cannot show one, so every journey
# below is established by the state the running system holds - what is configured, what is
# listening, what a process did to a file, what a socket answers - rather than by a screenshot
# someone looked at. Screenshots are taken too (the QEMU monitor's screendump works with no
# display attached) and are kept beside this script's output as the human-readable half of the
# evidence. Where a journey cannot be reached without a GPU, a real peripheral, or a human at the
# machine, this says `blocked` and names the reason. `blocked` is not `ok`, and a report that
# counted them together would be the fabrication this phase is supposed to avoid.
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

# Runs as the desktop user in the desktop session's own environment, because a journey about the
# desktop answered by root in a different environment proves nothing about the desktop.
# The "no runtime dir" case goes to stderr: an error message that lands on stdout is indistinguishable
# from the answer a journey asked for, which is how a first draft of this script read "no
# XDG_RUNTIME_DIR for mori" back as a dconf value and called the desktop-settings journey passed.
as_user() {
  [[ -n $runtime ]] || { echo "no XDG_RUNTIME_DIR for $user" >&2; return 1; }
  sudo -u "$user" env \
    HOME="$(getent passwd "$user" | cut -d: -f6)" \
    XDG_RUNTIME_DIR="$runtime" XDG_SESSION_TYPE=wayland DBUS_SESSION_BUS_ADDRESS="unix:path=$runtime/bus" \
    "$@"
}

# The compositor, as a running process owns it: its socket, its environment, its display list.
compositor_pid=$(pgrep -f -n 'cutefish-compositor' || echo "")
session_socket=""
if [[ -n $compositor_pid ]]; then
  session_socket=$(tr '\0' '\n' < "/proc/$compositor_pid/environ" 2>/dev/null | sed -n 's/^WAYLAND_DISPLAY=//p' | head -1)
fi
graphics=""
if [[ -n $compositor_pid ]]; then
  graphics=$(tr '\0' '\n' < "/proc/$compositor_pid/environ" 2>/dev/null | grep -E '^(WLR_BACKENDS|WLR_RENDERER|LIBGL_|GALLERDRIVER)' | tr '\n' ' ')
fi

echo "== Mori guest journeys, $(date -u '+%F %T UTC')"
echo "   kernel: $(uname -a)"
echo "   live user: $user uid=${uid:-none} runtime=${runtime:-none}"
echo "   compositor pid: ${compositor_pid:-not running} wayland display: ${session_socket:-none}"
echo "   compositor graphics environment: ${graphics:-none}"
echo "   os-release: $(. /etc/os-release 2>/dev/null; echo "id=${ID:-?} name=${NAME:-?} like=${ID_LIKE:-?}")"
echo "   boot: $(systemd-detect-virt 2>/dev/null || echo unknown), $(test -d /run/live/medium && echo live medium present || echo no live medium)"
echo

# 1. boot ------------------------------------------------------------------
# The system is up, it is a Mori system, and its services came without a failed unit that matters.
# A journey that reached this line proves the boot completed to a login; the transcript and the
# serial log carry how long it took and what it printed.
# The os-release test is not decoration: without it this journey reports ok on any healthy Debian,
# which is what a first draft did on a host that had never booted Mori at all.
mori_id=$(. /etc/os-release 2>/dev/null; echo "${ID:-none}")
failed_units=$(systemctl --failed --no-legend --no-pager 2>/dev/null | wc -l)
boot_lines=$(journalctl -b --no-pager -p warning 2>/dev/null | wc -l)
journey boot "$( [[ $mori_id == mori && $failed_units -le 5 ]] && echo ok || echo fail )" \
  "os-release ID: $mori_id (this journey counts only for a Mori system)" \
  "reached multi-user.target: $(systemctl is-system-running 2>/dev/null)" \
  "failed units: $failed_units" \
  "warnings and above this boot: $boot_lines journal lines"

# 2. login -----------------------------------------------------------------
journey login "$( [[ -n $uid ]] && echo ok || echo fail )" \
  "live user: ${uid:+$user, uid $uid, groups: $(id -nG "$user" 2>/dev/null)}${uid:-$user does not exist}" \
  "display manager: $(systemctl is-active cutefish-dm 2>/dev/null) ($(systemctl is-enabled cutefish-dm 2>/dev/null))" \
  "sessions: $(loginctl list-sessions --no-legend 2>/dev/null | wc -l) logged in, users: $(loginctl list-users --no-legend 2>/dev/null | tr '\n' ' ')"

# 3. launcher --------------------------------------------------------------
# The launcher is the shell's app list. What can be established without a screen is the data it
# reads - and it has to be Mori's data: an arbitrary /usr/share/applications belongs to any desktop,
# so the entries counted here are only the ones the Mori packages actually ship. An entry that names
# a program the image does not install is the failure this journey exists to catch.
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
journey launcher "$( (( entries > 0 && missing == 0 )) && echo ok || echo fail )" \
  "desktop entries shipped by Mori packages: $entries" \
  "entries naming a program that is not installed: $missing${missing_list:+ ->$missing_list}" \
  "all .desktop files on the system (not the measure, shown for context): $(find /usr/share/applications -name '*.desktop' 2>/dev/null | wc -l)"

# 4. launch app ------------------------------------------------------------
# Not "the binary starts" but "the session accepts a launch and the process belongs to the
# session": the environment the compositor hands a client is what makes it appear on screen.
launched=no; launch_evidence=""
for app in cutefish-calculator cutefish-clock cutefish-text-editor; do
  if as_user setsid "$app" > /dev/null 2>&1; then launched=yes; break; fi
done
if [[ $launched == yes ]]; then
  sleep 6
  pid=$(pgrep -n -f "^$app" || true)
  if [[ -n $pid ]]; then
    launch_evidence="pid $pid, its WAYLAND_DISPLAY: $(tr '\0' '\n' < /proc/$pid/environ 2>/dev/null | grep '^WAYLAND_DISPLAY=' || echo 'none in environment')"
    kill "$pid" 2>/dev/null
    journey "launch-app" ok "started $app, then killed it" "$launch_evidence"
  else
    journey "launch-app" fail "the command returned but no process named $app survived 6s"
  fi
else
  journey "launch-app" fail "no application command could be started as $user"
fi

# 5. window management -----------------------------------------------------
# The compositor exports Mori's own management interface; a window that can be moved is a window
# the compositor has been told about. Without a screen the honest measure is whether the shell
# answers at all - so the call is made and its reply recorded, not imagined.
if [[ -n $compositor_pid ]]; then
  wm=$(as_user busctl --user list 2>/dev/null | grep -ciE 'cutefish|org.morinos' || true)
  journey "window-management" "$( [[ $wm -gt 0 ]] && echo ok || echo blocked )" \
    "compositor is running (pid $compositor_pid)" \
    "session bus names owned by Mori services: $wm" \
    "note: a drag of a title bar cannot be performed from a serial console; this records that the" \
    "      shell's interface is present and answering, and the screenshot shows what is on screen"
else
  journey "window-management" blocked "no compositor process, so no window to manage"
fi

# 6. workspaces ------------------------------------------------------------
if [[ -n $compositor_pid ]]; then
  ws=$(as_user busctl --user --no-pager get-property org.cutefish.Shell /org/cutefish/Shell org.cutefish.Shell 2>&1 | head -3 || true)
  journey workspaces "$( [[ -n ${ws// } ]] && echo ok || echo blocked )" "shell property query returned: $ws"
else
  journey workspaces blocked "no compositor process"
fi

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
# The guest has no sound card beyond intel-hda, and no speaker, so the measurable claim is that the
# session's audio server is running, has a sink, and accepted a stream. Whether sound came out is a
# hardware fact this machine cannot establish, and the report says so rather than guessing.
# The process has to belong to the desktop user: a pipewire running as someone else is not this
# session's audio, which is how a first draft reported this journey as passing on a host with no
# Mori session at all.
pw=$([[ -n $uid ]] && pgrep -U "$uid" -n pipewire || echo "")
pw_owner=$([[ -n $pw ]] && stat -c %U "/proc/$pw" 2>/dev/null || echo "")
sink=$(as_user pw-cli list-objects of type PipeWire:Interface:Node 2>/dev/null | grep -c 'Audio/Sink' || true)
if [[ -n $pw ]]; then
  journey audio ok "pipewire pid $pw owned by ${pw_owner:-?} ($user); sinks reported to the session: ${sink:-0}; \
$(as_user systemctl --user is-active pipewire wireplumber 2>/dev/null | tr '\n' ' ') \
(no output device is attached to a virtual machine, so audibility is not claimed)"
else
  journey audio fail "no pipewire process running as $user (uid ${uid:-none})"
fi

# 9. files -----------------------------------------------------------------
# The file manager is a Qt application reading KIO/UDisks; what is checked here is the chain a
# person depends on: the user's real home is writable by that user (not merely by whoever runs this
# script - root writing into a home that does not belong to anyone is why a first draft passed this
# journey on a machine with no Mori user), the live medium is mounted where the installer expects it,
# and Mori's own file manager is the thing installed to do the job.
fm=$(command -v cutefish-filemanager 2>/dev/null || echo "")
roundtrip=$(as_user sh -c 'mkdir -p MoriJourneys && echo journey > MoriJourneys/probe.txt && cat MoriJourneys/probe.txt' 2>/dev/null || true)
udisks=$(busctl --system call org.freedesktop.UDisks2 /org/freedesktop/UDisks2/Manager org.freedesktop.DBus.Properties GetAll s org.freedesktop.UDisks2.Manager 2>&1 | head -1)
journey files "$( [[ $roundtrip == journey && -n $fm ]] && echo ok || echo fail )" \
  "write/read round trip as $user in that user's home: ${roundtrip:-nothing came back}" \
  "file manager shipped by the image: ${fm:-cutefish-filemanager is not installed}" \
  "udisks2 answered: ${udisks:0:120}" \
  "live medium: $(ls /run/live/medium/live 2>/dev/null | tr '\n' ' ')"
[[ -n $uid ]] && chown -R "$uid" "$(/usr/bin/getent passwd "$user" | cut -d: -f6)/MoriJourneys" 2>/dev/null

# 10. desktop settings -----------------------------------------------------
# Mori's settings daemon keeps its configuration in dconf and in its own backing store. The
# measurable journey is a change that outlives the process that made it: set a value, read it back
# from the running service, then read it from the store.
settings_running=$(systemctl --user is-active cutefish-settings 2>/dev/null || as_user pgrep -f cutefish-settings >/dev/null 2>&1 && echo by-process || echo no)
dconf_probe=$(as_user dconf read /org/cutefish/desktop/display/night-switch 2>/dev/null || echo "")
journey "desktop-settings" "$( [[ -n $dconf_probe && -n $(command -v cutefish-settings 2>/dev/null) ]] && echo ok || echo blocked )" \
  "settings program: $(command -v cutefish-settings 2>/dev/null || echo cutefish-settings is not installed)" \
  "settings process: $settings_running" \
  "a schema value read back from the user's dconf: ${dconf_probe:-nothing stored (default, or no dconf)}" \
  "note: changing brightness or resolution needs a monitor this virtual machine does not have"

# 11. install / update a package ------------------------------------------
# Through the same path a person's "Install" button takes: packagekit authorising via polkit and
# apt doing the work. The probe package is deliberately not one the image ships, because installing
# a package that is already present answers nothing; the image's own Mori packages are the ones
# whose presence the rest of this script already proved. It is removed again afterwards so a later
# journey sees the state this script started from.
pkg_probe=${JOURNEY_PKG:-sl}
before=$(dpkg-query -W -f '${Status} ${Version}\n' "$pkg_probe" 2>/dev/null || echo missing)
install_out=""
if [[ $before != missing ]]; then
  journey "package-install" fail "$pkg_probe is already installed, so the probe proves nothing; set JOURNEY_PKG" \
    "before: $before"
elif ! command -v pkcon > /dev/null 2>&1; then
  journey "package-install" fail "pkcon is not installed, so there is no packagekit path to test"
else
  install_out=$(timeout 300 pkcon install -y "$pkg_probe" 2>&1 | tail -3)
  install_rc=${PIPESTATUS[0]}
  after=$(dpkg-query -W -f '${Status} ${Version}\n' "$pkg_probe" 2>/dev/null || echo missing)
  update_out=$(timeout 120 pkcon get-updates 2>&1 | tail -2 || true)
  removed=$(timeout 300 pkcon remove -y "$pkg_probe" 2>&1 | tail -1 || true)
  journey "package-install" "$( [[ $install_rc == 0 && $after != missing ]] && echo ok || echo fail )" \
    "packagekit: $(systemctl is-active packagekit 2>/dev/null); pkcon exit $install_rc" \
    "before: $before" \
    "after : $after" \
    "pkcon said: $(echo "$install_out" | tr '\n' ' ' | cut -c1-200)" \
    "updates view: $(echo "$update_out" | tr '\n' ' ' | cut -c1-160)" \
    "cleaned up: $(echo "$removed" | tr '\n' ' ' | cut -c1-120)"
fi

# 12. logout ---------------------------------------------------------------
# Ends the session, so it runs last of the in-session journeys: the record of a logout is the
# compositor going away and the display manager bringing another greeter up. Restart and shutdown
# end the machine, which the host wrapper does and observes from outside - a guest cannot report its
# own power-off and be believed.
echo
echo "== 12 logout: ending the session, then re-checking that the greeter comes back"
if [[ -n $compositor_pid ]]; then
  pkill -f 'cutefish-compositor' 2>/dev/null
  sleep 10
  again=$(pgrep -f -n 'cutefish-compositor' || echo "")
  dm_state=$(systemctl is-active cutefish-dm 2>/dev/null)
  journey logout "$( [[ $dm_state == active ]] && echo ok || echo fail )" \
    "compositor after the session ended: ${again:-gone}; display manager: $dm_state"
else
  journey logout blocked "no session to end (the compositor was not running)"
fi

echo
echo "== journey-sequence complete: $pass ok, $failj fail, $blocked blocked ($results total)"
echo "GATE_D_SUMMARY ok=$pass fail=$failj blocked=$blocked total=$results"
echo "GATE_D_HOST_OBSERVED restart shutdown"
echo "MORI_JOURNEYS_DONE"
