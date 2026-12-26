#!/usr/bin/env python3
"""Own a QEMU serial unix socket: log everything, send what a fifo is given.

Why this exists
---------------
boot-iso.sh used -serial file:LOG. That captures the kernel's output, but it is a
one-way pipe: -monitor sendkey types into the guest's PS/2 keyboard (tty1), not into
the getty on ttyS0, so a validation run could watch a boot but never log in. QEMU
allows one chardev per serial port, so the fix is not a second output - it is a
two-way chardev with one process multiplexing it.

QEMU is the socket *server* (server,nowait) and only one client may be connected, so
this process holds that connection for the whole run and takes commands from a named
pipe instead of a second connection. Bytes written to the pipe are sent to the guest
with a carriage return appended, which is what a tty in canonical mode treats as Enter.

Nothing here waits for or interprets guest output: the caller greps the log. Inventing
a prompt matcher here would hide a hung boot inside a timeout.

While the driver is holding a line because the guest has not taken it yet, it is not also reading
guest output, so the transcript lags by that much. Nothing is lost - the kernel buffers both sides
- but a run that stalls reads as a pause in the log rather than as a broken console.

    serial-drive.py SOCKET LOG COMMAND_FIFO

Exit codes: 2 usage/socket error, 1 the console stopped accepting input or an unexpected I/O
error, 0 guest closed the socket.
"""

import errno
import os
import select
import socket
import sys
import time


# How long the driver will hold a line while the guest digests what it has already been given.
# See send_to_guest(): a write that finds the kernel buffer full is backpressure, not a dead
# console, and a console that accepts nothing at all for this many seconds really is gone.
# Override with SERIAL_DRIVE_SEND_WAIT for a self-test that wants the failure quickly.
SEND_WAIT = float(os.environ.get("SERIAL_DRIVE_SEND_WAIT", "300"))


class SendStalled(Exception):
    """The guest stopped accepting console input."""


def send_to_guest(conn, data, wait=None):
    """Deliver every byte of data, waiting for the guest to take it; return seconds waited.

    The connection is non-blocking so the logging side of the loop never stalls, which also means
    conn.send() raises BlockingIOError instead of blocking when the socket buffer is full. That
    happens whenever a host types a script faster than a TCG guest reads its serial port, and it
    clears by itself.

    conn.sendall() is deliberately not used here: on a non-blocking socket it can push part of the
    buffer and then raise, which leaves the caller unable to tell what the guest already received,
    so a retry would duplicate the front of the line.
    """
    wait = SEND_WAIT if wait is None else wait
    started = time.time()
    while data:
        try:
            sent = conn.send(data)
        except BlockingIOError:
            sent = 0
        if sent:
            data = data[sent:]
            continue
        if time.time() - started >= wait:
            raise SendStalled("%d byte(s) undelivered after %.0fs" % (len(data), wait))
        select.select([], [conn], [], 0.5)
    return time.time() - started


def main(argv):
    if len(argv) != 4:
        sys.stderr.write("usage: serial-drive.py SOCKET LOG COMMAND_FIFO\n")
        return 2

    sock_path, log_path, fifo_path = argv[1:4]

    if not os.path.exists(fifo_path):
        sys.stderr.write("error: no fifo at %s\n" % fifo_path)
        return 2
    if not os.path.exists(os.path.dirname(os.path.abspath(log_path))):
        sys.stderr.write("error: log directory does not exist: %s\n"
                         % os.path.dirname(os.path.abspath(log_path)))
        return 2

    # The socket is not checked for existence first, because it usually does not exist yet when
    # this starts: boot-iso.sh launches the driver alongside qemu, and qemu binds the chardev a
    # moment later. A pre-flight test for the file turned that ordinary race into an immediate
    # exit, which then left the writer blocking on an input pipe nobody was reading.
    conn = None
    deadline = time.time() + 120
    while conn is None:
        try:
            conn = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
            conn.connect(sock_path)
        except OSError as exc:
            conn.close()
            conn = None
            if exc.errno not in (errno.ECONNREFUSED, errno.ENOENT) or time.time() > deadline:
                sys.stderr.write("error: cannot connect to %s: %s\n" % (sock_path, exc))
                return 2
            time.sleep(0.25)

    conn.setblocking(False)
    log = open(log_path, "ab", buffering=0)
    log.write(b"\n==== serial-drive connected %s ====\n"
              % time.strftime("%Y-%m-%dT%H:%M:%S%z").encode())

    # O_RDWR so the writer never blocks waiting for a reader and EOF never spins.
    fd_flags = os.O_RDWR | os.O_NONBLOCK
    fifo = os.open(fifo_path, fd_flags)

    pending = b""
    try:
        while True:
            readable, _, _ = select.select([conn, fifo], [], [], 1.0)
            for source in readable:
                if source is conn:
                    try:
                        data = conn.recv(65536)
                    except BlockingIOError:
                        continue
                    if not data:
                        log.write(b"\n==== serial-drive: guest closed the socket ====\n")
                        return 0
                    log.write(data)
                else:
                    try:
                        chunk = os.read(fifo, 65536)
                    except BlockingIOError:
                        continue
                    if not chunk:
                        # A writer closed the pipe; reopen so the next write is seen.
                        os.close(fifo)
                        fifo = os.open(fifo_path, fd_flags)
                        continue
                    pending += chunk
                    while b"\n" in pending:
                        line, pending = pending.split(b"\n", 1)
                        if not line:
                            continue
                        try:
                            waited = send_to_guest(conn, line + b"\r")
                        except (SendStalled, OSError) as exc:
                            sys.stderr.write("error: console stopped accepting input: %s\n" % exc)
                            log.write(b"\n==== serial-drive: console stopped accepting input: "
                                      + str(exc).encode() + b" ====\n")
                            return 1
                        note = b""
                        if waited > 1:
                            note = b" [held %.1fs for the guest to catch up]" % waited
                        log.write(b"\n---- sent: " + line + b" ----" + note + b"\n")
    finally:
        for closer in (lambda: os.close(fifo), conn.close, log.close):
            try:
                closer()
            except OSError:
                pass


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv))
    except KeyboardInterrupt:
        sys.exit(130)
