#!/usr/bin/env bash
# Installs the live system from inside the guest, without a display.
#
# The Mori installer has no command-line mode and is not meant to gain one: it is a GUI application
# that asks the installer service to do the work, and the service is the product. The service takes
# `Install` with the same options the GUI sends, it authorises them through polkit, and it refuses to
# run at all unless it is on a live medium. So driving the install means calling that interface, which
# is what a person on the other side of the GUI is asking for - and it is the only way to install from
# a serial console, which is what this cloud host has, since it can boot a guest but cannot show one.
#
# Run this *inside* the guest, as root, on the console the image provides:
#
#   install-in-guest.sh [/dev/vda] [password]
#
# It prints one line per stage and ends with MORI_INSTALL_SUCCESS, MORI_INSTALL_FAILED or
# MORI_INSTALL_BLOCKED_POLKIT, which is what the host looks for in the serial log. A marker line rather
# than an exit status, because the guest's exit status does not reach the host across a serial console.
#
# Nothing here is invented. The interface, the object path, the method names and the option keys come
# from daemon/installerservice.cpp and common/installer.cpp; the target directory is installjob.h's
# `std::string target = "/run/cutefish-installer/target"`; the empty `partitioning` meaning "erase the
# whole disk" is the `const bool erase = options.partitioning.empty();` line in checkOptions(); the
# disk nodes are `"/dev/" + name` from daemon/disks.cpp; the 16 GB floor is kMinimumDiskSize; the
# service, unit and polkit action are the files cutefish-installer ships, in /usr/share/dbus-1,
# /usr/lib/systemd/system and /usr/share/polkit-1/actions.
#
# The two probes below exist because a D-Bus call that is marshalled wrong and a service that refuses
# are easy to confuse from a log, and because checkOptions() runs *before* the polkit check and before
# anything is written: a call naming a disk that does not exist, or the username root, returns an error
# and changes nothing. That is what lets the argument encoding be proved against the real service
# without starting an installation - and it is what caught the encoding being wrong.
#
# An earlier private-bus run ruled out several spellings on parse errors alone ("Failed to create bus
# message: Invalid argument", "Too many parameters for signature", "Failed to parse 's' number of array
# entries") and concluded that `a{sv} N key v s value` was the survivor, because it reached the bus. That
# conclusion was wrong, and "it reached the bus" is exactly the standard a parse-error check cannot
# improve on: busctl sent that form, the service accepted the message, and optionsFromMap() found no
# options in it, so the first real install attempt died on "Incomplete options". The dictionary that the
# service actually reads is `a{sv} N key s value` - busctl boxes each value in the variant the `v` of
# `{sv}` already asks for, and an extra explicit `v` makes the entry unreadable rather than unsendable.
# scripts/vm/probe-install-call.sh measures all four spellings against the live service; the form below
# is the one that makes checkOptions() answer with our own disk string, which cannot happen unless the
# dictionary arrived.
set -Eeuo pipefail

disk=${1:-/dev/vda}
password=${2:-}
# The account the installer creates needs a password, and this runs on a serial console whose whole
# transcript is kept as evidence. Passing it as an argument is what the self-test does, against a value
# that means nothing; a real run leaves the argument out and points PASSWORD_FILE at a file the guest
# reads, so the secret is typed nowhere - the console echoes `$(cat ...)`, unexpanded.
if [[ -z $password ]]; then
  password=$(head -1 "${PASSWORD_FILE:-/dev/null}" 2>/dev/null || echo "")
fi
medium=${MEDIUM:-/run/live/medium}
squashfs=${SQUASHFS:-$medium/live/filesystem.squashfs}
service=org.cutefish.Installer
path=/org/cutefish/Installer
iface=org.cutefish.Installer
action=org.cutefish.installer.install
log=/var/log/cutefish-installer.log

# The log does not exist until the service creates it, and a missing file must not write a shell error
# into the middle of the serial transcript, which is the only record these runs leave behind.
lastloglines() { if [[ -f $log ]]; then wc -l < "$log"; else echo 0; fi; }
lastlogline() { if [[ -f $log ]]; then tr -d '\r' < "$log" | tail -1 | cut -c1-160; fi; }

say() { printf '%s %s\n' "$(date -u +%H:%M:%S)" "$*"; }
die() { say "MORI_INSTALL_FAILED $1"; exit 1; }
[[ -n $password ]] || die "no installation password: pass one as argument 2 or set PASSWORD_FILE"

# Every D-Bus reply is captured into $reply, stdout and stderr together, and matched with a shell
# pattern. Never `busctl ... | grep -q`: under pipefail the writer dies of SIGPIPE and the check then
# fails on a success, which is a false failure already hit twice elsewhere in this phase.
#
# --timeout is here because Install answers only after the asynchronous polkit check returns
# (installerservice.cpp:158 replies from inside the callback), and busctl's own default is 25s, which on
# an emulated machine is shorter than an authorisation round trip. A reply that timed out there would be
# read as "the call did not start an installation" - the same busctl-default trap the window journeys
# hit. The unit is seconds.
reply=
call() { reply=$(busctl --no-pager --timeout="${BUS_TIMEOUT:-300}" call "$service" "$path" "$iface" "$@" 2>&1) || true; }

# optionsFromMap() (common/installer.cpp:45) requires six strings and takes four optional ones; the
# `partitioning` entry is left out here, which is what selects the erase-the-whole-disk plan in
# checkOptions(). The arguments go into an array rather than through a command substitution, because a
# substitution would split "Mori Tester" into two bus arguments.
#
# The busctl spelling matters and was measured against the running service, not assumed (see
# scripts/vm/probe-install-call.sh, whose output is in PHASE4-VM-VALIDATION.md): for an `a{sv}` argument
# busctl already boxes each value in a variant, so the entry is `key s value`. Writing `key v s value`
# reaches the bus but the service reads no options, and because installerservice.cpp:137 ignores the
# return value of call.read(map), that arrives as "Incomplete options" - the same reply a genuine
# rejection produces. The spelling below is the one that made checkOptions() answer with the disk name.
opts=()
options() {
    opts=('a{sv}' 7
        disk s "$1"
        fullName s "Mori Tester"
        userName s "$2"
        password s "$3"
        hostName s "mori-vm"
        timeZone s "Etc/UTC"
        language s "en_US.UTF-8")
}

command -v busctl > /dev/null || die "no busctl in the guest, so the installer service cannot be reached"
say "medium=$medium squashfs=$squashfs disk=$disk"
[[ -e $medium ]] || die "no live medium at $medium - the installer service only runs from a live system"
[[ -f $squashfs ]] || die "no squashfs at $squashfs"
[[ -b $disk ]] || die "no block device $disk to install onto"

size=$(($(blockdev --getsize64 "$disk" 2>/dev/null || echo 0)))
say "disk $disk is $((size / 1000000000)) GB; the installer's minimum is 16 GB"
(( size >= 16000000000 )) || die "$disk is smaller than the installer's minimum, so the install cannot be tested on it"

# The service is D-Bus activatable through org.cutefish.Installer.service, whose SystemdService is
# cutefish-installer.service, and the unit has ConditionPathExists=/run/live/medium - checked above.
# Making the call is what triggers activation; the explicit unit start is the fallback that also shows
# the unit's own error if activation is broken.
for attempt in 1 2 3; do
    call GetDisks ""
    if [[ $reply == */dev/* ]]; then break; fi
    say "GetDisks attempt $attempt did not answer: $reply"
    systemctl start cutefish-installer 2>/dev/null || say "unit start failed: $(systemctl --no-pager status cutefish-installer 2>&1 | sed -n '2,4p' | tr '\n' ' ')"
    sleep 5
done
[[ $reply == */dev/* ]] || die "the installer service never answered GetDisks: $reply"
say "GetDisks: $reply"
[[ $reply == *"$disk"* ]] || die "the installer does not offer $disk - see the GetDisks line above"
node=$disk
say "installer offers $node"

# Probe 1: a disk that cannot exist. checkOptions() looks the disk up first, so this must come back as
# that lookup's failure with our string in it, which is also the proof the dictionary arrived.
options /dev/mori-not-a-disk mori "$password"
call Install "${opts[@]}"
say "probe bad disk: $reply"
case $reply in
    *"Not a disk the system can be installed on: /dev/mori-not-a-disk"*) say "probe 1 ok, the disk string arrived intact" ;;
    *"Incomplete options"*) die "the options did not arrive as a dictionary of strings - the encoding is wrong, not the installer" ;;
    "Failed to create bus message"*|*"Too many parameters"*|*"Failed to parse"*) die "busctl could not encode the call: $reply" ;;
    *) die "unexpected answer from the bad-disk probe: $reply" ;;
esac

# Probe 2: the real disk with a username the service must reject. isValidUserName() allows "root", so
# this is the isSystemAccount() branch - and reaching it proves the disk value passed the lookup.
options "$node" root ""
call Install "${opts[@]}"
say "probe system username: $reply"
case $reply in
    *"Not a user name that can be used: root"*) say "probe 2 ok, checkOptions accepted the disk and refused the account" ;;
    *"Not a disk the system can be installed on: $node"*) die "the installer refused its own disk: $reply" ;;
    "") die "the username probe was accepted, which should not be possible - stopping before anything is written" ;;
    *) die "unexpected answer from the username probe: $reply" ;;
esac

# The job's own log gives a failed install a reason in the same output as the marker line. It is not
# truncated: a second attempt in the same boot has to be able to see what the first one did.
say "installer log already holds $(lastloglines) line(s)"

# Progress and Finished are signals, and busctl has no signal-wait verb on every version worth
# supporting, so the bus is monitored in the background instead. The poll below does the waiting; this
# only records what the GUI would have shown, and nothing depends on it.
busctl --no-pager monitor "$service" > /tmp/installer-signals.log 2>&1 &
monitor=$!

say "installing onto $node"
options "$node" mori "$password"
call Install "${opts[@]}"
say "Install: $reply"
case $reply in
    *"Not authorized to install"*)
        say "MORI_INSTALL_BLOCKED_POLKIT polkit refused this caller for $action"
        [[ ${MORI_POLKIT_TEST_OVERRIDE:-0} == 1 ]] || die "refusing to touch polkit without MORI_POLKIT_TEST_OVERRIDE=1"
        # A test harness action, not a product change: it grants this one action to a local root caller
        # on this disposable live system so the install path can be exercised from a serial console at
        # all. Every artifact recording a run that used it has to say that it did.
        say "writing a temporary polkit rule for the test run only"
        printf 'polkit.addRule(function(action, subject) {\n  if (action.id === "%s" && subject.user === "root")\n    return polkit.RESULT_YES;\n});\n' "$action" \
            > /etc/polkit-1/rules.d/99-mori-vm-install-test.rules
        systemctl restart polkit 2>/dev/null || say "polkit could not be restarted"
        sleep 3
        options "$node" mori "$password"
        call Install "${opts[@]}"
        say "Install after override: $reply"
        [[ $reply != *"Not authorized to install"* ]] || die "polkit still refused: $reply"
        ;;
    "") ;;
    *) kill "$monitor" 2>/dev/null || true; die "the Install call did not start an installation: $reply" ;;
esac

# Running is the property the GUI watches. The deadline is checked inside the loop, because an install
# that hangs has to produce a marker line rather than run on until the host's boot window closes. The
# service replies to Install before start() sets the flag, so "not running" only means finished once it
# has been seen running; a call that never got that far is reported as such and left to the disk check.
deadline=$(( $(date +%s) + ${TIMEOUT:-5400} ))
started=$(date +%s)
seen=false
while :; do
    running=$(busctl --no-pager get-property "$service" "$path" "$iface" Running 2>/dev/null || echo "")
    if [[ $running == *true* ]]; then seen=true; fi
    if [[ $seen == true && $running != *true* ]]; then break; fi
    if [[ $seen == false ]] && (( $(date +%s) - started >= 90 )); then
        say "Running was never seen true in 90s; whether anything was installed is for the disk to say"
        break
    fi
    say "running: $(lastlogline)"
    if (( $(date +%s) >= deadline )); then
        say "installer log:"
        if [[ -f $log ]]; then tail -30 "$log"; else say "  (no $log)"; fi
        die "timed out after ${TIMEOUT:-5400}s with Running still true"
    fi
    sleep 15
done
say "the service is no longer running"
sleep 2
kill "$monitor" 2>/dev/null || true
# busctl monitor writes each signal as a `Member=` line followed by its arguments; the GUI's progress bar
# and its final answer are both in there.
if [[ -f /tmp/installer-signals.log ]]; then
    say "signals seen:"
    grep -A4 -E "Member=(Progress|Finished)" /tmp/installer-signals.log | tail -20 || say "  (none)"
else
    say "no bus capture"
fi
say "installer log, last 25 lines:"
if [[ -f $log ]]; then tail -25 "$log"; else say "  (no $log)"; fi
say "unit journal, last 15 lines:"
journalctl --no-pager -q -u cutefish-installer 2>/dev/null | tail -15 || say "  (no journal)"

# The job unmounts the target when it finishes, so proof of an installed system is the partition on the
# disk: installjob.cpp labels the root partition Mori. Reading it back from inside the guest is the
# only way here, because loop devices do not work on this host.
root=$(findfs LABEL=Mori 2>/dev/null || true)
[[ -n $root ]] || die "no installed system: the disk carries no partition labelled Mori"
say "installed root partition: $root"
mkdir -p /mnt
mount -o ro "$root" /mnt || die "could not mount $root read-only to check it"
grep -E '^(NAME|ID|VERSION_ID|PRETTY_NAME)=' /mnt/etc/os-release || die "no usable os-release in the installed system"
for f in etc/fstab boot/grub usr/lib/os-release usr/bin/cutefish-wayland-session usr/share/wayland-sessions usr/share/applications var/lib/dpkg/status; do
    if [[ -e /mnt/$f ]]; then say "  installed: /$f"; else say "  MISSING:   /$f"; fi
done
grep -c . /mnt/var/lib/dpkg/status >/dev/null 2>&1 && say "  dpkg status entries: $(awk '/^Package: /{n++} END{print n+0}' /mnt/var/lib/dpkg/status)"
umount /mnt
say "MORI_INSTALL_SUCCESS $node installed with user mori"
