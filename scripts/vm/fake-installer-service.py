#!/usr/bin/env python3
"""A stand-in for cutefish-installer-service, used only to test install-in-guest.sh.

It is not the installer. Its one job is to report, as faithfully as dbus-python allows, what actually
arrived over the bus for an a{sv} argument, and to answer the way daemon/installerservice.cpp answers:
the same error names and the same English text, so the harness's expectations are tested rather than
the service's.
"""
import os
import sys
import dbus
import dbus.service
import dbus.mainloop.glib

NAME = "org.cutefish.Installer"
PATH = "/org/cutefish/Installer"
IFACE = "org.cutefish.Installer"
MODE = os.environ.get("FAKE_MODE", "ok")
LOG = os.environ.get("FAKE_LOG", "/root/p4/tmp/dbusprobe/arrived.log")
REQUIRED = ["disk", "fullName", "userName", "password", "hostName", "timeZone"]


def note(text):
    with open(LOG, "a") as handle:
        handle.write(text + "\n")
    print(text, flush=True)


class Installer(dbus.service.Object):
    def __init__(self, bus):
        super().__init__(bus, PATH)
        self.running = False

    @dbus.service.method(IFACE, in_signature="", out_signature="aa{sv}")
    def GetDisks(self):
        node = "/dev/vda" if MODE != "nooffer" else "/dev/sdb"
        note("GetDisks -> %s (mode %s)" % (node, MODE))
        return [dbus.Dictionary(
            {"path": dbus.String(node, variant_level=1),
             "model": dbus.String("Fake", variant_level=1),
             "size": dbus.UInt64(24000000000, variant_level=1),
             "removable": dbus.Boolean(False, variant_level=1)},
            signature="sv")]

    @dbus.service.method(IFACE, in_signature="a{sv}", out_signature="")
    def Install(self, options):
        note("Install called, %d keys: %s" % (len(options), sorted(options.keys())))
        for key in sorted(options.keys()):
            value = options[key]
            signature = getattr(value, "dbus_signature", None) or getattr(value, "variant_class", "?")
            note("  %-9s signature=%s type=%s value=%r" % (key, signature, type(value).__name__, str(value)))
        if MODE == "incomplete":
            raise dbus.exceptions.DBusException("org.freedesktop.DBus.Error.InvalidArgs", "Incomplete options")
        missing = [k for k in REQUIRED if k not in options]
        if missing:
            raise dbus.exceptions.DBusException("org.freedesktop.DBus.Error.InvalidArgs", "Incomplete options")
        if not isinstance(options.get("disk"), dbus.String):
            raise dbus.exceptions.DBusException("org.freedesktop.DBus.Error.InvalidArgs",
                                           "disk did not arrive as a string")
        offered = "/dev/vda" if MODE != "nooffer" else "/dev/sdb"
        if str(options["disk"]) != offered:
            raise dbus.exceptions.DBusException("org.freedesktop.DBus.Error.InvalidArgs",
                                           "Not a disk the system can be installed on: " + str(options["disk"]))
        if str(options["userName"]) == "root":
            raise dbus.exceptions.DBusException("org.freedesktop.DBus.Error.InvalidArgs",
                                           "Not a user name that can be used: root")
        note("  ACCEPTED disk=%s user=%s" % (options["disk"], options["userName"]))
        self.running = True

    @dbus.service.method("org.freedesktop.DBus.Properties", in_signature="ss", out_signature="v")
    def Get(self, interface, prop):
        if prop == "Running":
            return dbus.Boolean(self.running, variant_level=1)
        raise dbus.exceptions.DBusException("org.freedesktop.DBus.Error.UnknownProperty", "no such property")

    @dbus.service.signal(IFACE, signature="sd")
    def Progress(self, stage, fraction):
        pass

    @dbus.service.signal(IFACE, signature="bs")
    def Finished(self, success, error):
        pass


dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
bus = dbus.SessionBus() if os.environ.get("FAKE_ON", "session") == "session" else dbus.SystemBus()
name = dbus.service.BusName(NAME, bus)
service = Installer(bus)
# The install runs in the background in the real service; here it simply clears Running after a few
# seconds, which is what the harness polls for, and emits the two signals on the way.
from gi.repository import GLib

loop = GLib.MainLoop()
ticks = 0


def step():
    global ticks
    ticks += 1
    if ticks <= 2:
        service.Progress("Unpacking the live system", ticks * 0.4)
        return True
    if service.running:
        service.running = False
        service.Finished(True, "")
        note("Finished emitted; Running now false")
    return False


GLib.timeout_add_seconds(4, step)
# The service stays on the bus until the runner kills it, so the harness sees a live peer for the whole
# time it polls Running - only the test ends, not the connection.
GLib.timeout_add_seconds(600, lambda: loop.quit())
loop.run()
