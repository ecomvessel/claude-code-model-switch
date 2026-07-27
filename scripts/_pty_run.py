#!/usr/bin/env python3
"""Run a command attached to a real PTY, feed it one line of input, relay its output.

Used by test-install.sh to exercise install.sh's interactive confirmation prompt, which
reads from /dev/tty. Piping into `script` is not portable enough for this (on BSD/macOS
the piped bytes do not reliably reach the child's terminal), so we drive a PTY directly.

Usage:  _pty_run.py <answer> <command> [args...]
Exits with the command's exit status.
"""
import os
import pty
import select
import signal
import sys

TIMEOUT_SECONDS = 20

if len(sys.argv) < 3:
    sys.stderr.write("usage: _pty_run.py <answer> <command> [args...]\n")
    sys.exit(2)

answer, cmd = sys.argv[1], sys.argv[2:]

pid, fd = pty.fork()
if pid == 0:  # child: becomes the command, with the PTY as its controlling terminal
    os.execvp(cmd[0], cmd)
    os._exit(127)

os.write(fd, (answer + "\n").encode())

chunks = []
timed_out = False
while True:
    try:
        readable, _, _ = select.select([fd], [], [], TIMEOUT_SECONDS)
    except (OSError, ValueError):
        break
    if not readable:
        timed_out = True
        break
    try:
        data = os.read(fd, 4096)
    except OSError:
        break  # EIO on macOS when the child exits and closes the PTY
    if not data:
        break
    chunks.append(data)

os.close(fd)

if timed_out:
    # Closing the PTY usually SIGHUPs the child, but a child that ignores SIGHUP
    # would otherwise block waitpid forever and hang CI. Kill it outright.
    for sig in (signal.SIGTERM, signal.SIGKILL):
        try:
            os.kill(pid, sig)
        except ProcessLookupError:
            break
        _, status = os.waitpid(pid, os.WNOHANG)
        if status or _:
            break
    try:
        os.waitpid(pid, 0)
    except (ChildProcessError, OSError):
        pass
    sys.stdout.write(b"".join(chunks).decode("utf-8", "replace").replace("\r\n", "\n"))
    sys.stderr.write(
        "\n_pty_run.py: child produced no output for %ds — killed.\n" % TIMEOUT_SECONDS
    )
    sys.exit(124)  # conventional timeout status, distinct from any install.sh exit code

_, status = os.waitpid(pid, 0)

sys.stdout.write(b"".join(chunks).decode("utf-8", "replace").replace("\r\n", "\n"))
sys.stdout.flush()

if hasattr(os, "waitstatus_to_exitcode"):
    sys.exit(os.waitstatus_to_exitcode(status))
sys.exit(status >> 8 if status >> 8 else 1)
