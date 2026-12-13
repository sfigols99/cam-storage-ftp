# Validation

`make check` validates Compose and shell syntax. `make infra-check` initializes providers without a backend, runs format and configuration checks, then tests mocked OpenTofu plans for the SSH-only baseline, configured FTP ingress and opt-in private S3. Mock plans use no AWS credentials.

`make local-test` uses random loopback ports, a dedicated Compose project and disposable volumes. It checks the built-in web endpoints and manager HTTP download, actual passive FTP, restriction of uploads/overwrites/deletes, shared quota enforcement, key-based manager SFTP, retention across restart, cleanup preview, state backup and restore, authentication logging, a critical storage alert and explicit FTPS with a locally trusted certificate. It also checks SSH local forwarding to the web and SFTP ports when run by an unprivileged user with a local OpenSSH server installed.

On 2026-12-13 the Compose suite, OpenTofu 1.13.11 checks and all three mock plans passed. Cloud-init schema validation passed on an Ubuntu 24.04 container. A real plan and provisioning in Frankfurt, camera behavior over its 4G SIM and a live S3 migration still need verification with the operator's AWS account and hardware.
