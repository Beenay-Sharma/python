#!/usr/bin/env python3
"""Googly eyes cursor poller.

Talks to Hyprland's command socket directly (no hyprctl spawn per tick) and
streams the global cursor position as "x y" lines on stdout at a fixed rate.
The QML widget reads those lines with a SplitParser.

Cost is ~0.03 ms per query, so 30 Hz here is essentially free.
"""

import json
import os
import socket
import sys
import time

RATE = float(os.environ.get("GOOGLY_EYES_RATE", "30"))


def command_socket_path():
    sig = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE") or ""
    runtime = os.environ.get("XDG_RUNTIME_DIR") or ""
    if not sig or not runtime:
        return None
    return os.path.join(runtime, "hypr", sig, ".socket.sock")


def query(path):
    try:
        s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        s.connect(path)
        s.sendall(b"j/cursorpos")
        s.shutdown(socket.SHUT_WR)
        buf = b""
        while True:
            chunk = s.recv(4096)
            if not chunk:
                break
            buf += chunk
        s.close()
        obj = json.loads(buf)
        return (int(obj["x"]), int(obj["y"]))
    except Exception:
        return None


def main():
    path = command_socket_path()
    interval = 1.0 / max(1.0, RATE)
    while True:
        pos = query(path) if path else None
        if pos is not None:
            sys.stdout.write("%d %d\n" % pos)
            sys.stdout.flush()
        time.sleep(interval)


if __name__ == "__main__":
    main()