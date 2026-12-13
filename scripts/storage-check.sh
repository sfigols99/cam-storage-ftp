#!/usr/bin/env bash
source "$(dirname -- "${BASH_SOURCE[0]}")/common.sh"

read -r disk_percent inode_percent recordings_kib quota_bytes < <(
    compose exec -T sftpgo sh -es <<'SH'
        dir=/srv/sftpgo/data/recordings
        disk=$(df -P "$dir" | awk 'NR==2 {gsub(/%/, "", $5); print $5}')
        inodes=$(df -Pi "$dir" | awk 'NR==2 {gsub(/%/, "", $5); print $5}')
        used=$(du -sk "$dir" | cut -f1)
        printf "%s %s %s %s\n" "$disk" "$inodes" "$used" "$CAMERA_QUOTA_BYTES"
SH
) || die "Could not read recording filesystem usage."
for value in "$disk_percent" "$inode_percent" "$recordings_kib" "$quota_bytes"; do
    [[ $value =~ ^[0-9]+$ ]] || die "Unexpected storage usage value."
done
(( quota_bytes > 0 )) || die "CAMERA_QUOTA_BYTES must be positive."

recordings_percent=$((recordings_kib * 1024 * 100 / quota_bytes))
printf 'Disk %s%%, inodes %s%%, local recordings %s KiB (~%s%% of the camera quota)\n' \
    "$disk_percent" "$inode_percent" "$recordings_kib" "$recordings_percent"
level=OK
if (( disk_percent >= 90 || inode_percent >= 90 || recordings_percent >= 90 )); then
    level=CRITICAL
elif (( disk_percent >= 80 || inode_percent >= 80 || recordings_percent >= 80 )); then
    level=WARNING
fi

if [[ $level != OK ]]; then
    message="$level: disk $disk_percent%, inodes $inode_percent%, local recordings ~$recordings_percent% of quota"
    printf '%s\n' "$message" >&2
    if [[ -n ${ALERT_HOOK:-} ]]; then
        [[ $ALERT_HOOK = /* && -x $ALERT_HOOK ]] || die "ALERT_HOOK must be an absolute executable path."
        "$ALERT_HOOK" "$message"
    fi
fi
[[ $level != CRITICAL ]]
