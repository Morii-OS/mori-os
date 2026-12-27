#!/usr/bin/env bash
# Asks Mori's own session interface to restart or power off, from inside the guest.
#
# This is half of the restart and shutdown journeys; the verdict is not here. A machine that has
# powered off cannot report its own power off, and a machine that reboots loses the shell that asked,
# so anything this script concluded about what happened next would be a guess about its own death.
# What it does report is the two things that are true at the moment of writing: that the request was
# made through the product's interface, and what the bus answered.
#
#   bash power-in-guest.sh restart|shutdown          (root, on the machine under test)
#
# The interface is the one the shell's own power menu calls: org.cutefish.Session at /Session,
# methods logout, reboot and powerOff (mori-core/session/application.cpp). Root does not call it
# directly - the session object belongs to the desktop user's bus, and calling from root's bus would
# ask a different session, or none.
set -uo pipefail

action=${1:?usage: power-in-guest.sh restart|shutdown}
case "$action" in
  restart)  method=reboot ;;
  shutdown) method=powerOff ;;
  *) echo "POWER_BAD_ACTION $action"; exit 2 ;;
esac

user=${JOURNEY_USER:-mori}
uid=$(id -u "$user" 2>/dev/null || echo "")
runtime=$([[ -n $uid ]] && echo "/run/user/$uid" || echo "")
home=$(getent passwd "$user" 2>/dev/null | cut -d: -f6)
compositor=$(pgrep -f -n 'cutefish-compositor' || echo "")
socket=""
[[ -n $compositor ]] && socket=$(tr '\0' '\n' < "/proc/$compositor/environ" 2>/dev/null | sed -n 's/^WAYLAND_DISPLAY=//p' | head -1)

echo "== power-in-guest $action (method $method) at $(date -u '+%F %T %Z')"
echo "   session user: $user uid=${uid:-none} compositor=${compositor:-none} wayland=${socket:-none}"

# The same precondition the logout journey learned to check: a call that never reached a bus is not
# a power request, and waiting for the machine to obey it wastes the run.
if [[ -z $runtime || ! -S $runtime/bus ]]; then
  echo "POWER_NO_SESSION no session bus for $user at ${runtime:-none}/bus"
  exit 1
fi

# Printed before the call, because the console may not survive long enough to print it afterwards.
echo "POWER_REQUEST $method $(date -u +%s)"
reply=$(sudo -u "$user" env \
  "HOME=$home" "XDG_RUNTIME_DIR=$runtime" "XDG_SESSION_TYPE=wayland" "XDG_CURRENT_DESKTOP=Mori" \
  "DBUS_SESSION_BUS_ADDRESS=unix:path=$runtime/bus" \
  ${socket:+WAYLAND_DISPLAY=$socket} \
  busctl --no-pager --user call org.cutefish.Session /Session org.cutefish.Session "$method" 2>&1)
rc=$?
echo "POWER_REPLY rc=$rc ${reply:-(void method, no answer)}"
echo "POWER_DONE $method"
