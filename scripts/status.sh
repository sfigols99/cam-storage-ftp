#!/usr/bin/env bash
source "$(dirname -- "${BASH_SOURCE[0]}")/common.sh"

compose ps -a
endpoint=$(compose port sftpgo 2121)
python3 - "${endpoint##*:}" <<'PY'
import socket
import sys

try:
    with socket.create_connection(("127.0.0.1", int(sys.argv[1])), timeout=5) as conn:
        greeting = conn.recv(512)
        if not greeting.startswith(b"220"):
            sys.exit("FTP did not return a welcome message.")
except OSError as error:
    sys.exit(f"FTP listener unavailable: {error}")
print("FTP listener returned its welcome message.")
PY

compose logs --since 15m --no-color --no-log-prefix sftpgo | python3 -c '
import json
import sys

failures = 0
for line in sys.stdin:
    try:
        entry = json.loads(line)
    except ValueError:
        continue
    if entry.get("sender") == "connection_failed":
        failures += 1
print(f"Authentication failures in retained logs (last 15 min): {failures}")
'
