#!/usr/bin/env bash
source "$(dirname -- "${BASH_SOURCE[0]}")/common.sh"

[[ $# == 1 && $1 == /* ]] || die "Usage: $0 /absolute/path/pre-update-state.tar"
lock_maintenance
compose config --quiet
[[ -n $(compose ps -q sftpgo) ]] || die "Start the existing service before updating."
compose pull sftpgo
backup_state "$1"

if ! compose up -d --wait --wait-timeout 90; then
    die "Update failed. See docs/maintenance.md to roll back the image and restore $1."
fi
