# Implementation backlog

Track current task status and dependencies in the [Linear project](https://linear.app/sergi-figols-ors/project/cam-storage-ftp-492093d2ec2b).

## Pending deployment tasks

The code for SER-95 to SER-106 is in place. The remaining work is operator-run and follows the [deployment guide](deployment.md). Steps marked **(authorization)** create cost or expose services and need explicit approval first.

1. **Merge the MVP branch.** Open and merge the PR from `codex/ser-97-camera-storage-mvp` to `main`. The instance clones from GitHub.
2. **Prepare the workstation.** Install OpenTofu and AWS CLI v2. Configure a short-lived, non-root AWS profile with Lightsail and Budgets permissions. Check it with `aws sts get-caller-identity`.
3. **Check regional availability.** Confirm the `micro_3_0` bundle, the active `ubuntu_24_04` blueprint and the `eu-central-1a` zone with the read-only commands in the deployment guide.
4. **Create the instance key.** Run `ssh-keygen -t rsa -b 3072 -f ~/.ssh/cam-storage-lightsail`.
5. **Fill in the variables.** In the local, git-ignored tfvars file:
   - replace the placeholder `admin_ssh_cidr` (`203.0.113.10/32`) with the operator's public IPv4 `/32`;
   - set a real `budget_email`;
   - leave `enable_ftp_ingress` unset.

   OpenTofu loads `terraform.tfvars` automatically. Any other file name, such as `vars.tfvars`, needs `-var-file`.
6. **Review the plan.** Create the remote state bucket and `backend.s3.tfbackend` as described in the deployment guide. Run `tofu init -backend-config=backend.s3.tfbackend` and `tofu plan -out=camera.plan`. Check that the plan contains only the key, the instance, the static IP and its attachment, the SSH firewall rule and the budget.
7. **(authorization) Apply the plan.** This starts the cost of about USD 7/month.
8. **Bootstrap the host.**
   - Verify the SSH host key and wait for `cloud-init status --wait`, then reconnect.
   - Clone the repository to `/opt/cam-storage-ftp`.
   - Create `.env` with mode 0600, `FTP_BIND_IP=0.0.0.0`, `FTP_PUBLIC_IP=<static IP>` and `FTP_PORT=21`.
   - Check the disk with `df -h` and set the quota.
   - Run `deploy.sh` and `status.sh`.
9. **Provision accounts.** Open the SSH tunnel and create the WebAdmin administrator. Generate the manager key (`~/.ssh/cam-storage-manager`) and run `provision-users.py`.
10. **Enable monitoring.** Install the `cam-storage-monitor` systemd timer and confirm alert delivery.
11. **(authorization) Open FTP ingress.** Set `enable_ftp_ingress = true`, review a new plan, then apply it.
12. **Configure the camera.**
    - Confirm the GENBOLT model, firmware and passive FTP support, plus FTPS support if wanted.
    - Configure it as described in [camera setup](camera-setup.md).
13. **Run the live acceptance test.** Test over the camera's 4G connection:
    - upload an event, then download it and check that it plays;
    - trigger repeated events and check that file names are unique;
    - check that the tunnel works and that the firewall exposes only the required ports;
    - check the budget email.

    Record the camera model, firmware, bitrate and results in Linear under SER-104 and SER-106.
14. **Take the first backup.** Run `backup-config.sh` and store the archive off-host.

## [SER-95: Validate pricing, camera compatibility and open-source stack](https://linear.app/sergi-figols-ors/issue/SER-95/validate-pricing-camera-compatibility-and-open-source-stack)

Record current official pricing for Frankfurt: USD 7 Linux IPv4 bundle, 1 GB RAM / 40 GB SSD, static IP attachment rules, transfer accounting and overages, snapshots, taxes and optional storage. Verify Ubuntu 24.04 blueprint and bundle via read-only discovery. Verify SFTPGo CE image, license, SQLite, FTP/PASV/FTPS support and any CE restrictions on object storage. Verify Terraform license requirement: current Terraform is BSL, so resolve the exclusively-open-source requirement using an agreed version/tool (e.g. OpenTofu), without silently changing the requested stack. Confirm GENBOLT model, firmware, passive FTP, FTPS, directory creation, naming and overwrite behavior. Acceptance: dated source links, compatibility matrix and explicit go/no-go decisions; no paid resources created.

Source: supplied Camera FTP Server specification. Cost target: USD 7/month before taxes. No AWS apply, paid provisioning or recording deletion without explicit authorization.

## [SER-96: Create repository foundation and English documentation](https://linear.app/sergi-figols-ors/issue/SER-96/create-repository-foundation-and-english-documentation)

Initialize cam-storage-ftp with open-source license, README, architecture, deployment, camera setup, security, maintenance and costs documentation. Preserve all supplied requirements in English. Include .gitignore for .env, keys, Terraform state/plan/tfvars, SQLite and recordings; .env.example with placeholders. Add Makefile and source layout. Acceptance: reproducible documented workflow and no committed secrets; link Linear project and repository.

Source: supplied Camera FTP Server specification. Cost target: USD 7/month before taxes. No AWS apply, paid provisioning or recording deletion without explicit authorization.

## [SER-97: Implement minimal Lightsail infrastructure and cost guardrails](https://linear.app/sergi-figols-ors/issue/SER-97/implement-minimal-lightsail-infrastructure-and-cost-guardrails)

Terraform/OpenTofu decision from compatibility task must be resolved first. Region eu-central-1; configurable verified Ubuntu 24.04 blueprint and 1 GB / 40 GB IPv4 bundle; attached static IP; SSH key only, configurable admin CIDR, port 21 and PASV TCP 50000-50010 (configurable). Do not expose HTTP/WebAdmin/WebClient or administrative SFTP publicly; handle IPv6 consistently. AWS Budget default USD 15 configurable with alert recipient configured by operator. Optional object storage disabled by default; no RDS/NAT/LB/ECS/Kubernetes. Outputs: IP and SSH tunnel instructions. Acceptance: fmt/validate and inspected plan show intended resources only; budget explicitly documented as an alert, not a spending cap. Never apply without authorization.

Source: supplied Camera FTP Server specification. Cost target: USD 7/month before taxes. No AWS apply, paid provisioning or recording deletion without explicit authorization.

## [SER-98: Bootstrap Ubuntu securely with cloud-init](https://linear.app/sergi-figols-ors/issue/SER-98/bootstrap-ubuntu-securely-with-cloud-init)

Install Docker Engine and Compose via official supported packages; enable service and basic unattended security updates. SSH keys only, no root login/password login. Use owned persistent directories and least privilege; avoid world-readable config. Do not put runtime passwords, AWS keys or tokens in cloud-init, Terraform variables/state or outputs. Upload secrets separately over SSH. Acceptance: cloud-init validation and documented idempotent provisioning with no embedded secrets; Docker port publishing does not bypass host firewall policy.

Source: supplied Camera FTP Server specification. Cost target: USD 7/month before taxes. No AWS apply, paid provisioning or recording deletion without explicit authorization.

## [SER-99: Configure pinned SFTPGo CE with persistent SQLite and passive FTP](https://linear.app/sergi-figols-ors/issue/SER-99/configure-pinned-sftpgo-ce-with-persistent-sqlite-and-passive-ftp)

Compose with explicitly pinned verified image (prefer digest), SQLite persistence, separate recordings volume, restart policy, supported healthcheck and bounded log rotation. Configure public passive IP and ports 50000-50010. Publish administrative HTTP and SFTP only to 127.0.0.1. No privileged containers. Use built-in WebAdmin/WebClient; do not build a custom UI. Acceptance: docker compose config and local passive upload pass; restart retains users/config/recordings, healthcheck works on chosen image; local ports avoid host SSH collision.

Source: supplied Camera FTP Server specification. Cost target: USD 7/month before taxes. No AWS apply, paid provisioning or recording deletion without explicit authorization.

## [SER-100: Provision camera, storage manager and administrator permissions](https://linear.app/sergi-figols-ors/issue/SER-100/provision-camera-storage-manager-and-administrator-permissions)

Bootstrap credentials outside Terraform/cloud-init and keep secrets mode 0600. Camera restricted to recordings; upload and required mkdir/list only, deny delete/overwrite where firmware allows. Storage manager shares recordings and can browse/download/delete via WebClient/SFTP; no admin rights. Administrator manages WebAdmin. Enforce shared-volume quota semantics for camera uploads; propose initial 25 GiB quota with >=10 GiB system reserve and validate actual usable disk. Acceptance: negative authorization tests, shared-folder access, quota enforcement and no secret in logs; explicitly document any necessary camera permission exception.

Source: supplied Camera FTP Server specification. Cost target: USD 7/month before taxes. No AWS apply, paid provisioning or recording deletion without explicit authorization.

## [SER-101: Harden access and document FTP/FTPS over dynamic 4G](https://linear.app/sergi-figols-ors/issue/SER-101/harden-access-and-document-ftpftps-over-dynamic-4g)

Configure brute-force protection with conservative thresholds suitable for cellular NAT; SSH restricted to operator CIDR and all admin services loopback-only. Document FTP credential/video exposure; FTPS optional only after camera verification, include certificate trust/renewal and data-channel encryption. Do not rely on fixed camera source IP; passive FTP behind carrier NAT must work. Acceptance: public port exposure checked, SSH tunnels work for web and SFTP, credential rotation documented; no public admin endpoint.

Source: supplied Camera FTP Server specification. Cost target: USD 7/month before taxes. No AWS apply, paid provisioning or recording deletion without explicit authorization.

## [SER-102: Implement safe deployment and maintenance scripts](https://linear.app/sergi-figols-ors/issue/SER-102/implement-safe-deployment-and-maintenance-scripts)

Bash: `deploy.sh`, `status.sh`, `storage-check.sh`, `cleanup.sh`, `backup-config.sh`, `restore-config.sh` and `update.sh`. Use strict error handling and proper quoting. Cleanup dry-run by default, scoped selection, explicit confirmation before deletion. Back up SQLite consistently (online backup or controlled stop), configs and credentials encrypted/off-host with restricted permissions; backup excludes recordings unless explicitly requested. Restore validates archives/paths and asks before replacing data; update pinned image after config backup, with rollback. Acceptance: scripts pass shell checks and tests for failure paths; deploy/update never delete recordings, no compose down -v.

Source: supplied Camera FTP Server specification. Cost target: USD 7/month before taxes. No AWS apply, paid provisioning or recording deletion without explicit authorization.

## [SER-103: Add lightweight storage and service monitoring](https://linear.app/sergi-figols-ors/issue/SER-103/add-lightweight-storage-and-service-monitoring)

Local systemd timer or cron, no paid monitoring stack. Report disk space, recording volume, FTP/container health and auth failures, with 80% warning / 90% critical alerts and configurable delivery. Distinguish filesystem and camera quota usage. Bound log volume; document response to quota-full and alert delivery failures. Acceptance: threshold tests, health failure simulations and documented notification setup; no automatic recording deletion or expensive cloud telemetry.

Source: supplied Camera FTP Server specification. Cost target: USD 7/month before taxes. No AWS apply, paid provisioning or recording deletion without explicit authorization.

## [SER-104: Build offline and local integration validation](https://linear.app/sergi-figols-ors/issue/SER-104/build-offline-and-local-integration-validation)

CI: format/validate IaC without AWS credentials, Compose validation, shell lint and useful script tests. Local Docker integration: FTP login, PASV upload, camera delete/overwrite denial, manager access/delete on disposable fixtures, quota exceed, persistence after restart, healthcheck and SSH tunnel behavior where possible. Pin dependencies/actions, keep workflow permissions minimal; no AWS apply or paid resource creation. Acceptance: reproducible commands, test report and explicit distinction between tests executed and pending live-camera/AWS tests.

Source: supplied Camera FTP Server specification. Cost target: USD 7/month before taxes. No AWS apply, paid provisioning or recording deletion without explicit authorization.

## [SER-105: Prepare optional object storage migration](https://linear.app/sergi-figols-ors/issue/SER-105/prepare-optional-object-storage-migration)

Follow CE capability/license verification. Compare Lightsail Object Storage vs S3 including storage, requests, egress and current SDK/provider support; choose only if useful. Keep disabled by default and preserve camera hostname/IP/login/PASV setup. Define quota behavior, key security, consistency, migration verification and rollback; retain local files until explicit deletion authorization. Acceptance: documented opt-in implementation and tests with disposable data; no automatic paid bucket creation.

Source: supplied Camera FTP Server specification. Cost target: USD 7/month before taxes. No AWS apply, paid provisioning or recording deletion without explicit authorization.

## [SER-106: Complete operator runbook and live acceptance checklist](https://linear.app/sergi-figols-ors/issue/SER-106/complete-operator-runbook-and-live-acceptance-checklist)

English docs covering AWS credentials with least privilege, local tests, deployment, GENBOLT settings, SSH tunnels, file download/manual cleanup, backup/restore, controlled updates, costs and optional storage. Include disk capacity: 25 GiB at 1 Mbps continuous is about 2.5 days, so measure actual camera bitrate/duty cycle. Document single-instance/local-disk failure and external backup options. Safe destroy procedure exports desired recordings/config, requires confirmation, and warns of permanent local disk loss. Acceptance: offline validation report; AWS deployment and real GENBOLT tests remain explicitly pending until authorized.

Source: supplied Camera FTP Server specification. Cost target: USD 7/month before taxes. No AWS apply, paid provisioning or recording deletion without explicit authorization.
