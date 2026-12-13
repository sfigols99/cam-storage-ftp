#!/usr/bin/env bash
source "$(dirname -- "${BASH_SOURCE[0]}")/common.sh"

[[ $# == 1 && $1 == /* ]] || die "Usage: $0 /absolute/path/state.tar"
lock_maintenance
backup_state "$1"
