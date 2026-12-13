# Operate the service

Run the host commands from the original Compose checkout. Keep `.env` and the Compose project name stable across upgrades. The recordings volume is separate from application state.

| Task | Command or interface |
| --- | --- |
| Start or reconcile the pinned service | `./scripts/deploy.sh` |
| Check container health, the FTP listener and recent authentication failures | `./scripts/status.sh` |
| Check disk, inodes and estimated local recording usage | `./scripts/storage-check.sh` |
| Browse, download and delete | WebClient or tunneled SFTP as the storage manager |

## Monitor

The storage check writes a warning at 80% and a critical message at 90%. It compares the allocated recording space against `CAMERA_QUOTA_BYTES`, so its estimate includes filesystem overhead. SFTPGo separately enforces byte and file counts on the shared virtual folder. Keep the two quota settings aligned.

For a checkout at `/opt/cam-storage-ftp` owned by `ubuntu`, install the supplied local timer:

```sh
sudo install -m 0644 config/systemd/cam-storage-monitor.{service,timer} /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now cam-storage-monitor.timer
journalctl -u cam-storage-monitor.service
```

By default alerts go to the local journal. For unattended operations, set `ALERT_HOOK=/absolute/path/to/your-executable` in `/etc/cam-storage-monitor.env`. The timer runs the hook with one message argument at each check while usage exceeds a threshold. Configure the destination and throttling in that operator-owned hook, then test delivery. The receiver can use an existing mail or notification service. Check the journal if the hook fails.

Respond to low space by exporting needed files, then removing selected recordings in WebClient or via SFTP. At quota exhaustion, uploads fail until enough space is freed.

## Manual cleanup

Prefer WebClient for arbitrary file names. For a known list of paths, run `cleanup.sh` on your workstation with the SFTP tunnel open. It prints paths by default and requires the word `DELETE` when you opt into deletion.

```sh
./scripts/cleanup.sh 'events/clip 001.mp4' 'events/clip 002.mp4'
SFTP_IDENTITY_FILE="$HOME/.ssh/cam-storage-manager" \
  ./scripts/cleanup.sh --delete 'events/clip 001.mp4' 'events/clip 002.mp4'
```

Use the manager's key and a previously verified SFTP host key. The server updates quota counters during deletion. If files are changed outside SFTPGo, scan the shared folder quota in WebAdmin before resuming uploads.

## Back up and restore

`./scripts/backup-config.sh /absolute/private/path/state.tar` briefly stops SFTPGo and copies the persistent state with a consistent SQLite snapshot. The archive is created with mode 0600. It can contain password hashes, SFTP host keys and FTPS keys. Encrypt it with your backup tool and keep a copy off the instance, along with `.env`, the deployed Git revision and any required IAM configuration. Export important recordings through the tunnel separately.

Use the same pinned SFTPGo version that produced a backup. Pause camera uploads, then run `./scripts/restore-config.sh /absolute/private/path/state.tar` and type `RESTORE`. The script validates the archive, stops SFTPGo and keeps the previous state in a separate directory. Keep FTP paused until you verify the service, users and shared folder, and scan the folder quota in WebAdmin. The restored quota counters may precede the recordings currently on disk.

## Update and roll back

Record the current Git commit and image digest. Review the new release and its database migration notes, then check out an updated revision with a new pinned digest. In a maintenance window, run:

```sh
./scripts/update.sh /absolute/private/path/pre-update-state.tar
./scripts/status.sh
```

The update pulls the pinned image, backs up state, recreates the service and waits for its healthcheck. Verify camera upload and manager access afterward. If the upgrade fails, return to the last working Git revision and `.env`, pause the camera, restore the pre-update archive and run `./scripts/deploy.sh`. Rescan the shared quota before resuming the camera. The backup and update scripts leave the recordings volume in place.
