# Requirements

Implement an open-source, simple, secure and inexpensive 24/7 FTP server for a GENBOLT 4G camera. The complete implementation is tracked in Linear; this document preserves the supplied technical scope in English.

## Infrastructure
AWS Lightsail, eu-central-1, Ubuntu 24.04 LTS; target USD 7/month before taxes, 1 GB RAM / 40 GB SSD. Verify current prices, availability and compatibility. Use IaC, a static public IP, minimal firewall, cloud-init, connection outputs and a configurable AWS Budget (default USD 15/month). Object storage off by default. Avoid RDS, NAT Gateway, load balancers, ECS and Kubernetes.

## Service
Docker Compose and SFTPGo Community Edition with SQLite. Plain FTP for compatibility, passive ports initially 50000–50010, correct public IP advertisement, optional FTPS, administrative SFTP, WebAdmin and WebClient. Persistent configuration/database/recordings, automatic restart, verified healthcheck, bounded logs, pinned image. No custom web UI.

## Accounts
Camera: recording directory only, minimum upload permissions, no administrative rights, no deletion/overwrite when compatible, configurable quota.
Storage manager: WebClient/SFTP browse, download and delete.
Administrator: WebAdmin user, permission and quota management.

## Storage
Local disk initially; reserve OS/Docker/log space and prevent the camera filling the filesystem. Optional Lightsail Object Storage or S3 must preserve camera FTP configuration. Manual cleanup only; no automatic recording deletion.

## Security
SSH key authentication, no SSH password/root login, configurable admin source IP. Do not expose web or administrative SFTP publicly; use SSH tunnels. Brute-force defense, no privileged containers, no repository secrets, placeholder environment example. Protect IaC state and configuration; do not inject secrets into cloud-init or IaC state. Document 4G dynamic IP limitations and plaintext FTP risks/FTPS alternatives.

## Monitoring
Lightweight disk usage, recording volume, FTP/container health and auth failures. Warning at 80%, critical at 90%. Avoid expensive monitoring services.

## Maintenance
Bash scripts: deploy, status, storage-check, cleanup, backup-config, restore-config and update. Cleanup supports dry-run and asks before deletion. Updates/deployments preserve recordings. Back up SQLite consistently.

## Validation
FTP login/passive transfer, negative user permission tests, quota enforcement, restart persistence, SSH tunnels, maintenance scripts, IaC validation and Compose validation. Run available local checks without creating AWS resources; report live-camera/AWS tests as pending until performed.

## Documentation and workflow
English code/comments/technical documentation. README and runbooks cover architecture, prerequisites, AWS credentials, local tests, AWS deployment, GENBOLT configuration, tunneled web access, file download/deletion, monthly costs, optional storage and safe destruction.

Inspect existing work, consult official sources, identify incompatibilities, plan, implement, validate and report generated files, costs, limitations and pending work. Prioritize KISS, YAGNI, security and cost.

Never run apply, provision AWS resources or delete data without explicit authorization.
