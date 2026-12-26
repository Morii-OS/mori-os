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

    serial-drive.py SOCKET LOG COMMAND_FIFO

Exit codes: 2 usage/socket error, 1 unexpected I/O error, 0 guest closed the socket.
"""

import errno
import os
import select
import socket
import sys
import time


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
                        if line:
                            try:
                                conn.sendall(line + b"\r")
                                log.write(b"\n---- sent: " + line + b" ----\n")
                            except OSError as exc:
                                sys.stderr.write("error: send failed: %s\n" % exc)
                                return 1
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
