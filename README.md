# cam-storage-ftp

Low-cost recording storage for a GENBOLT camera connected through 4G.

## Status

Project planning and repository foundation. The service is not implemented or deployable yet.

[Linear project](https://linear.app/sergi-figols-ors/project/cam-storage-ftp-492093d2ec2b)

## Intended architecture

One AWS Lightsail Linux instance in Frankfurt (eu-central-1), Ubuntu 24.04 LTS, 1 GB RAM and 40 GB local SSD. Docker Compose runs SFTPGo Community Edition with SQLite, passive FTP and the built-in WebAdmin/WebClient.

- Public: FTP TCP 21 and configurable passive TCP ports 50000–50010.
- SSH TCP 22: keys only and restricted to a configurable operator CIDR.
- Administrative HTTP and SFTP: loopback bindings accessed using SSH tunnels.
- Separate camera upload account, storage manager and administrator.
- Persistent configuration, SQLite and recordings; no automatic deletion.
- Object storage optional and disabled by default, subject to CE compatibility verification.

## Cost target

USD 7/month before taxes for the base Lightsail IPv4 bundle. The official pricing page advertises 1 GB RAM, 40 GB SSD and 2 TB transfer at this price; check Frankfurt availability and transfer accounting before deployment. [Cost assumptions](docs/costs.md).

No RDS, NAT Gateway, load balancer, Kubernetes, ECS or custom web UI. Default AWS Budget alert target: USD 15/month; this does not stop spending.

## Implementation plan

See [backlog](docs/backlog.md), [requirements](docs/requirements.md) and [architecture decisions](docs/architecture.md). Code and technical documentation use English.

Resolve Terraform's current BSL license versus the exclusively-open-source requirement before selecting the IaC tool. Verify SFTPGo CE storage capabilities and the exact camera firmware before committing to a version or backend.

## Authorization boundary

Do not run Terraform apply, create AWS resources or delete recordings without explicit authorization. This foundation contains no AWS deployment commands and has created no AWS resources.

## License

MIT. Third-party software retains its own license.
