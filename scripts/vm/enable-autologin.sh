#!/usr/bin/env bash
# Makes the installed system start a Mori session on a machine that has no screen, and says so on disk.
#
# The installed image boots to the display manager: the journeys run there found `cutefish-greeter` as
# the only compositor and no session for the user, because a greeter waits for somebody at a keyboard
# and this host has a serial line and no display. The live image reaches a session because live-config
# logs its user in automatically. So the installed system is given the same starting condition by the
# documented route - the display manager's own Autologin section - and the journeys then exercise
# the product's real session
# startup path, not a hand-built substitute: the same session file, the same PAM session, the same
# user D-Bus and compositor a person at the machine would get.
#
# This is a change to the *installed test system* on a disposable qcow2, made by the validation harness,
# and it is recorded in /etc/mori-validation-harness.note on that system so anyone reading the disk
# later can tell what was configured and what shipped.
#
# Suspend is masked for the same reason it was masked on the live run: a live Mori guest put itself to
# sleep 12 minutes into an installation and the run was lost, and a journey run cannot be trusted if
# the machine can sleep halfway through it.
set -uo pipefail

say() { printf '%s %s\n' "$(date -u +%H:%M:%S)" "$*"; }
die() { say "MORI_AUTOLOGIN_FAILED $1"; exit 1; }

session=${SESSION_ID:-mori-wayland}
user=${AUTOLOGIN_USER:-mori}
conf=/etc/cutefish-dm.conf

say "== configuring the installed system for a headless session, $(date -u '+%F %T UTC')"
grep -E '^(ID|PRETTY_NAME)=' /etc/os-release || die "this is not a Mori system"
[[ -d /usr/share/wayland-sessions ]] || die "no wayland-sessions directory"
ls -l /usr/share/wayland-sessions/
[[ -f /usr/share/wayland-sessions/$session.desktop ]] || die "no session $session (no $session.desktop on disk)"

# The display manager on this image is cutefish-dm, whose configuration is the single file
# /etc/cutefish-dm.conf (daemon/main.cpp:35, daemon/config.cpp:38-41 read Autologin/User,
# Autologin/Session and Autologin/Relogin, and the session is named by its id without the .desktop
# suffix - daemon.cpp:190 hands that id to findSession). The first version of this script wrote
# /etc/sddm.conf.d/90-mori-validation-autologin.conf instead, on the assumption that a Mori display
# manager reads sddm's configuration because it began as a fork of it. It does not: nothing reads that
# path, so the file was inert and the reboot it was written for would have come back to the same
# greeter. It is removed here rather than left behind as a trap for the next person.
rm -f /etc/sddm.conf.d/90-mori-validation-autologin.conf && say "removed the inert /etc/sddm.conf.d file from the earlier attempt"
rmdir /etc/sddm.conf.d 2>/dev/null || true

if [[ -f $conf ]]; then
    say "an existing $conf is kept as $conf.mori-harness-backup and this section is appended"
    cp "$conf" "$conf.mori-harness-backup"
    grep -n '^\[' "$conf" | sed 's/^/   | existing section at line /'
    grep -qi '^\[Autologin\]' "$conf" && die "$conf already configures Autologin - not overwriting an operator's choice"
    printf '\n[Autologin]\nUser=%s\nSession=%s\nRelogin=true\n' "$user" "$session" >> "$conf"
else
    mkdir -p /etc
    printf '# Written by scripts/vm/enable-autologin.sh on the disposable validation VM.\n# The product default is a greeter that asks for a password; this host has no display to ask at.\n[Autologin]\nUser=%s\nSession=%s\nRelogin=true\n' "$user" "$session" > "$conf" || die "cannot write $conf"
fi
say "wrote $conf:"
sed 's/^/   | /' "$conf"

# A marker on the disk itself, so the change outlives this transcript.
if ! grep -q 'autologin' /etc/mori-validation-harness.note 2>/dev/null; then
    { printf '# validation harness changes to this installed test system\n'
      printf '# %s scripts/vm/enable-autologin.sh: [Autologin] in /etc/cutefish-dm.conf\n' "$(date -u '+%F %T UTC')"
      printf '# %s scripts/vm/inspect-installed.sh: console=ttyS0 appended to /boot/grub/grub.cfg\n' "$(date -u '+%F %T UTC')"
      printf '# %s sleep targets masked so a run cannot be interrupted by an idle suspend\n' "$(date -u '+%F %T UTC')"
    } >> /etc/mori-validation-harness.note || say "note: could not write /etc/mori-validation-harness.note"
fi
tail -6 /etc/mori-validation-harness.note 2>/dev/null | sed 's/^/   | /'

systemctl mask --quiet sleep.target suspend.target hibernate.target hybrid-sleep.target 2>/dev/null \
    && say "sleep targets masked" || say "could not mask sleep targets"
say "display manager unit: $(systemctl is-active cutefish-dm 2>&1 | head -1), $(systemctl is-enabled cutefish-dm 2>&1 | head -1)"
say "next boot starts the session without a keyboard; power cycle the VM to apply it"
say MORI_AUTOLOGIN_DONE
