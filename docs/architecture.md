# Architecture

```mermaid
flowchart LR
    Cam["GENBOLT camera over 4G"] -->|"Passive FTP or explicit FTPS"| FTP["Lightsail static IPv4 and firewall"]
    FTP --> Service["SFTPGo CE in Docker Compose"]
    Operator["Operator"] -->|"Key-authenticated SSH tunnel"| Service
    Service --> DB["SQLite and host keys"]
    Service --> Recordings["Recordings on local SSD"]
```

Lightsail runs Ubuntu 24.04 LTS in Frankfurt by default. The firewall allows SSH from the operator's IPv4 CIDR. Camera ingress is enabled after setup and consists of FTP TCP 21 and the configured passive range (TCP 50000–50010 by default). The camera initiates both connections, which suits 4G carrier NAT. WebAdmin, WebClient and SFTP are published on host loopback only.

SFTPGo runs as UID 1000 with a pinned image digest, automatic restart, bounded container logs and a built-in HTTP healthcheck. The Docker `state` volume holds SQLite, server keys and runtime configuration. The separate `recordings` volume holds recordings and user home directories. Mounts are managed by Docker so the same setup works with rootful and rootless Docker.

The camera and manager share the same SFTPGo virtual folder. The camera can list, upload and make directories. The manager uses WebClient or SFTP to list, download and delete. The separate administrator account manages accounts, permissions, quotas and storage.

OpenTofu applies the Terraform-format configuration in `terraform/`. OpenTofu is MPL-2.0 and meets the open-source engine requirement. Current HashiCorp Terraform releases use the Business Source License. SFTPGo CE is AGPL-3.0-only with the upstream notice. [OpenTofu license](https://github.com/opentofu/opentofu/blob/main/LICENSE) · [Terraform license](https://github.com/hashicorp/terraform/blob/main/LICENSE) · [SFTPGo CE](https://github.com/drakkan/sftpgo/tree/v2.8.0)

The single instance and local SSD are the baseline to keep recurring cost predictable. Copy configuration and important recordings off the instance if you need recovery after disk or instance loss.
