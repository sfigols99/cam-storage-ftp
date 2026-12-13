#!/usr/bin/env bash
set -euo pipefail

usage() {
    printf 'Usage: %s [--delete] FILE [FILE ...]\n' "${0##*/}" >&2
    printf 'File paths are relative to /recordings on the local SFTP tunnel.\n' >&2
    exit 2
}

delete=false
if [[ ${1:-} == --delete ]]; then
    delete=true
    shift
fi
(($# > 0)) || usage

# Exclude SFTP batch metacharacters, absolute paths and dot components.
paths=()
for file in "$@"; do
    if [[ ! $file =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.\ -]*(/[a-zA-Z0-9_][a-zA-Z0-9_.\ -]*)*$ ]]; then
        printf 'Use WebClient for this file name: %q\n' "$file" >&2
        exit 2
    fi
    paths+=("/recordings/$file")
done

printf '%s\n' "${paths[@]}"
$delete || exit 0
[[ -t 0 ]] || { printf 'Open a terminal to confirm deletion.\n' >&2; exit 1; }
read -r -p 'Delete these recordings? Type DELETE: ' answer
[[ $answer == DELETE ]] || { printf 'Deletion canceled.\n' >&2; exit 1; }

sftp_user=${SFTP_USER:-storage-manager}
[[ $sftp_user =~ ^[a-zA-Z0-9][a-zA-Z0-9_.-]*$ ]] || usage
options=(-P "${SFTP_PORT:-2222}" -o BatchMode=yes -o StrictHostKeyChecking=yes)
if [[ -n ${SFTP_IDENTITY_FILE:-} ]]; then
    options+=(-i "$SFTP_IDENTITY_FILE" -o IdentitiesOnly=yes)
fi
# SFTPGo updates the shared quota when it handles deletion.
printf 'rm "%s"\n' "${paths[@]}" | sftp "${options[@]}" -b - "$sftp_user@127.0.0.1"
