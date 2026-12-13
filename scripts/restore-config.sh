#!/usr/bin/env bash
source "$(dirname -- "${BASH_SOURCE[0]}")/common.sh"

[[ $# == 1 && $1 == /* && -f $1 ]] || die "Usage: $0 /absolute/path/state.tar"
lock_maintenance

# Validate and restore from the same private copy.
archive=$(mktemp)
running=
finish_restore() {
    local status=$?
    trap - EXIT
    rm -f -- "$archive"
    if [[ -n $running ]]; then
        compose start sftpgo || status=1
    fi
    exit "$status"
}
trap finish_restore EXIT
cp -- "$1" "$archive"

python3 - "$archive" <<'PY'
import sys
import tarfile
from pathlib import PurePosixPath

with tarfile.open(sys.argv[1], "r:") as archive:
    seen = set()
    for member in archive:
        path = PurePosixPath(member.name)
        if (
            not path.parts or path.parts[0] != "runtime" or ".." in path.parts
            or path in seen or not (member.isfile() or member.isdir())
        ):
            sys.exit(f"Unsafe backup entry: {member.name!r}")
        seen.add(path)
    db = archive.extractfile("runtime/sftpgo.db")
    if db is None or db.read(16) != b"SQLite format 3\x00":
        sys.exit("Backup does not contain a valid SFTPGo SQLite file.")
PY

printf 'Restore replaces the active configuration and keeps the recordings and previous configuration.\n'
confirm RESTORE

running=$(compose ps -q sftpgo)
if [[ -n $running ]]; then
    compose stop sftpgo
fi
# The container shell expands these variables and reads the archive from stdin.
# shellcheck disable=SC2016
compose run --rm --no-deps -T --entrypoint /bin/sh sftpgo -ec '
    umask 077
    cd /var/lib/sftpgo
    stage=$(mktemp -d .restore.XXXXXXXX)
    trap '\''rm -rf -- "$stage"'\'' EXIT
    tar --no-same-owner --no-same-permissions -xf - -C "$stage"
    if [ -d runtime ]; then
        previous=$(mktemp -d previous.XXXXXXXX)
        mv runtime "$previous/"
        if ! mv "$stage/runtime" ./runtime; then
            mv "$previous/runtime" ./runtime
            exit 1
        fi
        printf "Previous configuration: /var/lib/sftpgo/%s/runtime\n" "$previous"
    else
        mv "$stage/runtime" ./runtime
    fi
' <"$archive"
printf 'Configuration restored. Run status.sh to verify the service.\n'
