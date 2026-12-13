#!/usr/bin/env bash
source "$(dirname -- "${BASH_SOURCE[0]}")/common.sh"

lock_maintenance
compose config --quiet
domain=$(public_web_domain)
if [[ -z ${COMPOSE_FILE:-} && -n $domain ]]; then
    ensure_public_certificate "$domain"
fi
compose up -d --wait --wait-timeout 90
