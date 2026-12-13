# Architecture and decisions

## Minimal design

GENBOLT 4G camera -> passive FTP (optional verified FTPS) -> SFTPGo CE -> local SSD recordings.
Operator -> key-authenticated SSH tunnel -> loopback WebAdmin/WebClient and SFTP.
SFTPGo uses persistent SQLite and configuration, separate from recordings.

Use a single Lightsail instance, with an attached static public IPv4 address and no extra managed services. Configure passive advertisement with that IP. The camera's dynamic carrier IP prevents depending on a fixed source allowlist; validate connectivity behind carrier NAT.

## Security

Plain FTP exposes credentials and recordings in transit. Prefer FTPS only when the camera supports trusted certificates and encrypted data connections. Never imply that passive FTP provides encryption.

Apply least privilege to camera uploads; deny deletion and overwrite where compatible. A storage manager can browse/download/delete the same recording directory without administration rights. Shared-folder quota accounting must be verified.

Only SSH and FTP ports are public; SSH is restricted to the operator CIDR. Keep admin HTTP and administrative SFTP bound to loopback. Account for IPv6 and Docker firewall behavior. SSH disallows root and password login. Enable bounded logs and brute-force protection without accidentally banning a shared cellular NAT.

Provision runtime secrets after bootstrap through SSH, never through IaC variables, cloud-init or state. Keep backups encrypted and restricted. IaC state and plans remain private.

## Pending decisions

- Verify current Ubuntu 24.04 blueprint and USD 7 bundle in eu-central-1.
- Resolve requested Terraform versus exclusively-open-source licensing; OpenTofu is a candidate, not an already approved substitution.
- Pin a verified SFTPGo CE image and license; verify optional object-storage support in that release.
- Check actual GENBOLT model and firmware for PASV, FTPS, naming, mkdir and overwrite behavior.
- Confirm healthcheck mechanism and available utilities in the pinned container.
- Select an inexpensive alert destination and consistent SQLite backup method.

## Delivery sequence

Compatibility and costs -> repository foundation -> IaC/bootstrap/Compose -> users/quotas/security -> maintenance/monitoring -> local validation -> operator runbook.
Optional object storage follows validated local storage.

Infrastructure remains a single point of failure. No automatic recording deletion. Deployment and updates must preserve recording volumes; destruction requires export and explicit confirmation.
