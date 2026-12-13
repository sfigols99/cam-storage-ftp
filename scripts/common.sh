#!/usr/bin/env bash
set -euo pipefail

root_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root_dir"
env_file=${CAM_STORAGE_ENV_FILE:-.env}

die() {
    printf '%s\n' "$*" >&2
    exit 1
}

compose() {
    [[ -f $env_file ]] || die "Missing $env_file. See docs/deployment.md."
    docker compose --env-file "$env_file" "$@"
}

lock_maintenance() {
    umask 077
    exec 9>.maintenance.lock
    flock -n 9 || die "Another maintenance operation is running."
}

confirm() {
    local keyword=$1 answer
    [[ -t 0 ]] || die "Open a terminal to confirm this operation."
    printf 'Type %s to continue: ' "$keyword" >&2
    read -r answer
    [[ $answer == "$keyword" ]] || die "Operation canceled."
}

backup_state() (
    local destination=$1 temporary running=
    [[ ! -e $destination && ! -L $destination ]] || die "Backup file already exists."
    temporary=$(mktemp -- "${destination}.XXXXXX")
    # Called by the EXIT trap in this subshell.
    # shellcheck disable=SC2329
    finish_backup() {
        local status=$?
        trap - EXIT
        rm -f -- "$temporary"
        if [[ -n $running ]]; then
            compose start sftpgo || status=1
        fi
        exit "$status"
    }
    trap finish_backup EXIT

    running=$(compose ps -q sftpgo)
    if [[ -n $running ]]; then
        compose stop sftpgo
    fi
    # A stopped server gives SQLite a consistent snapshot, including any WAL.
    compose run --rm --no-deps -T --entrypoint /bin/sh sftpgo -ec '
        cd /var/lib/sftpgo
        test -f runtime/sftpgo.db
        exec tar -cf - runtime
    ' >"$temporary"
    ln -- "$temporary" "$destination"
    printf 'State backup written to %s\n' "$destination"
)
