#!/usr/bin/env bash
set -euo pipefail

root_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root_dir"
env_file=${CAM_STORAGE_ENV_FILE:-.env}

die() {
    printf '%s\n' "$*" >&2
    exit 1
}

env_value() {
    sed -n "s/^$1=//p" "$env_file" | tail -n 1
}

public_web_domain() {
    [[ -f $env_file ]] || return 0
    env_value PUBLIC_WEB_DOMAIN
}

compose() {
    [[ -f $env_file ]] || die "Missing $env_file. See docs/deployment.md."
    local files=()
    # An explicit COMPOSE_FILE (used by the tests) takes precedence.
    if [[ -z ${COMPOSE_FILE:-} && -n $(public_web_domain) ]]; then
        files=(-f docker-compose.yml -f docker-compose.public-web.yml)
    fi
    docker compose --env-file "$env_file" "${files[@]}" "$@"
}

# Obtain the first Let's Encrypt certificate for the public WebClient.
# SFTPGo renews it afterwards. Needs TCP 80 open to the instance.
ensure_public_certificate() {
    local domain=$1 certs=/var/lib/sftpgo/runtime/certs http_port
    http_port=$(env_value PUBLIC_HTTP_PORT)
    [[ $domain =~ ^[A-Za-z0-9]([A-Za-z0-9.-]{0,251}[A-Za-z0-9])?$ ]] ||
        die "PUBLIC_WEB_DOMAIN must be a plain DNS name."
    if compose run --rm --no-deps -T --entrypoint /bin/sh sftpgo -ec \
        'test -s "$1.crt" && test -s "$1.key"' sh "$certs/$domain" 2>/dev/null; then
        return 0
    fi
    # A running container that already publishes the challenge port holds TCP 80.
    if [[ -n $(compose ps -q sftpgo) ]] && compose port sftpgo 8081 >/dev/null 2>&1; then
        compose stop sftpgo
    fi
    printf 'Requesting a certificate for %s from Let'"'"'s Encrypt.\n' "$domain"
    compose run --rm --no-deps -T -p "0.0.0.0:${http_port:-80}:8081" \
        --entrypoint /bin/sh sftpgo -ec \
        'umask 077; mkdir -p /var/lib/sftpgo/runtime; exec sftpgo acme run --config-dir /var/lib/sftpgo/runtime'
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
