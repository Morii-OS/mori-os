#!/usr/bin/env bash
# Which D-Bus client can hand cutefish-installer an a{sv} dictionary that it can read?
#
# The first install attempt got "Incomplete options" back from a call that named all six keys
# optionsFromMap() requires (common/installer.cpp:45). daemon/installerservice.cpp:137 does not check
# the return of call.read(map), so a dictionary that fails to deserialise arrives as an empty map and
# is reported as "options are wrong" - which is indistinguishable, from the reply alone, from the
# service genuinely rejecting the options. Before the install script is trusted to call Install, the
# encoding has to be proved against the real service.
#
# checkOptions() runs after optionsFromMap() and before polkit and before anything is written, so a
# call naming a disk that does not exist answers with "Not a disk the system can be installed on:
# /dev/mori-not-a-disk". Getting *that* string back is the proof: it can only be produced once the
# dictionary was read and the disk key was found in it.
#
# Four spellings, each attempted once, each answer printed verbatim:
#   busctl  as install-in-guest.sh sends it now        a{sv} 6 disk v s ...
#   busctl  with the key signature spelled out          a{sv} 6 s disk v s ...
#   busctl  with no variant wrapper                     a{sv} 6 disk s ...
#   gdbus   which takes GVariant text and wraps the values as variants itself
#
# Nothing is installed and no disk is written: every call below names a disk that does not exist, so
# the service refuses in checkOptions() before it reaches polkit, the job, or the device.
set -uo pipefail

service=org.cutefish.Installer
path=/org/cutefish/Installer
iface=org.cutefish.Installer
bad=/dev/mori-not-a-disk

say() { printf '%s %s\n' "$(date -u +%H:%M:%S)" "$*"; }

say "clients: busctl=$(command -v busctl || echo absent) gdbus=$(command -v gdbus || echo absent)"
say "interface as the service advertises it:"
busctl --no-pager introspect "$service" "$path" 2>&1 | tr -d '\t' | grep -A1 -i "method name=\"Install\"" | head -6

probe() {
    local label=$1
    shift
    local out
    out=$("$@" 2>&1) || true
    printf 'MORI_PROBE %s -> %s\n' "$label" "$(printf '%s' "$out" | tr '\n\r' '  ' | cut -c1-160)"
    case $out in
        *"Not a disk the system can be installed on: $bad"*) say "MORI_PROBE_OK $label: the dictionary arrived and the disk key was read" ;;
        *"Incomplete options"*) say "MORI_PROBE_EMPTY $label: the service read no options from this call" ;;
        *) say "MORI_PROBE_OTHER $label" ;;
    esac
}

# The six keys optionsFromMap() requires, same values every time, so only the encoding differs.
probe "busctl a{sv} N key v s value" \
    busctl --no-pager --timeout=60 call "$service" "$path" "$iface" Install \
    'a{sv}' 6 disk v s "$bad" fullName v s "Mori Tester" userName v s "mori" \
    password v s "probe-not-a-real-password" hostName v s "mori-vm" timeZone v s "Etc/UTC"

probe "busctl a{sv} N s key v s value" \
    busctl --no-pager --timeout=60 call "$service" "$path" "$iface" Install \
    'a{sv}' 6 s disk v s "$bad" s fullName v s "Mori Tester" s userName v s "mori" \
    s password v s "probe-not-a-real-password" s hostName v s "mori-vm" s timeZone v s "Etc/UTC"

probe "busctl a{sv} N key s value" \
    busctl --no-pager --timeout=60 call "$service" "$path" "$iface" Install \
    'a{sv}' 6 disk s "$bad" fullName s "Mori Tester" userName s "mori" \
    password s "probe-not-a-real-password" hostName s "mori-vm" timeZone s "Etc/UTC"

if command -v gdbus > /dev/null; then
    probe "gdbus GVariant a{sv}" \
        gdbus call --system --dest "$service" --object-path "$path" \
        --method org.cutefish.Installer.Install \
        "{'disk':<'$bad'>, 'fullName':<'Mori Tester'>, 'userName':<'mori'>, 'password':<'probe-not-a-real-password'>, 'hostName':<'mori-vm'>, 'timeZone':<'Etc/UTC'>}"
else
    say "no gdbus in this image"
fi

say "probe done; disks on the guest are: $(lsblk -n -o NAME,TYPE | tr '\n' ' ')"
say MORI_PROBE_SNAPSHOT_DONE
