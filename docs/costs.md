# Costs

Pricing checked against https://aws.amazon.com/lightsail/pricing/ on 2026-12-13.

| Component | Baseline assumption |
| --- | --- |
| Linux/Unix public IPv4 bundle | USD 7/month; 1 GB RAM, 40 GB SSD, advertised 2 TB transfer |
| SQLite and local recording storage | Included within the instance disk; reserve capacity for OS, Docker and logs |
| Object storage | Disabled |
| Snapshots / external backups | Not included; choose explicitly and price before enabling |
| DNS / domain / paid telemetry | Not required for the initial design |
| Taxes and transfer overage | Additional if applicable |

The page advertises the bundle, but regional bundle availability, Ubuntu blueprint, attached versus detached static IP charges and transfer accounting must be verified before deployment. Do not rely on free-tier credits to meet the recurring cost target. Unused static IPs, snapshots, buckets and storage/transfer beyond allowances can keep generating charges.

A USD 15/month AWS Budget is an alert, not a hard cap. Include an operator notification destination and document delivery limitations.

Propose a starting camera quota of 25 GiB, only after confirming actual usable filesystem capacity and at least 10 GiB system reserve. At a constant 1 Mbps this stores about 2.5 days, before protocol overhead; event recording may last longer. Measure actual bitrate and duty cycle.

No automatic retention or deletion. When quota is exhausted, uploads must fail safely and the operator must receive a warning before that point (80% and 90% thresholds). Single-instance local SSD is not a backup.

## Verification sources for implementation

- [Lightsail pricing](https://aws.amazon.com/lightsail/pricing/)
- [Lightsail documentation](https://docs.aws.amazon.com/lightsail/)
- [AWS Budgets](https://docs.aws.amazon.com/cost-management/latest/userguide/budgets-managing-costs.html)
- [SFTPGo source and license](https://github.com/drakkan/sftpgo)
- [Terraform license](https://github.com/hashicorp/terraform/blob/main/LICENSE)
- [OpenTofu](https://opentofu.org/)

Only Lightsail's advertised base bundle was checked in this planning pass. Other compatibility and pricing checks are tracked in SER-95.
