#!/usr/bin/env bash
source "$(dirname -- "${BASH_SOURCE[0]}")/common.sh"

lock_maintenance
compose config --quiet
compose up -d --wait --wait-timeout 90
