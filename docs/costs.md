# Costs and recording capacity

AWS lists the Lightsail Linux/Unix IPv4 bundle with 1 GB of RAM, 40 GB SSD, 2 vCPUs and 2 TB of transfer at **USD 7/month before taxes**. On 2026-12-13 the AWS Price List catalog also listed the matching Frankfurt SKU `UEGY3G989H6EXSVX` at USD 0.0094/hour. Confirm account availability and the live bundle price before applying. [Lightsail pricing](https://aws.amazon.com/lightsail/pricing/) · [AWS Price List catalog](https://pricing.us-east-1.amazonaws.com/offers/v1.0/aws/AmazonLightsail/current/index.json) · [Bundle API example](https://docs.aws.amazon.com/cli/latest/reference/lightsail/get-bundles.html)

| Item | Cost behavior |
| --- | --- |
| Lightsail instance with attached static IPv4 | Published monthly cap of USD 7 for the base bundle |
| Detached static IPv4 | AWS lists USD 0.005/hour after more than one hour unattached |
| Local recordings and SQLite | Included in the instance's SSD allowance |
| Transfer | Upload and download count toward the allowance. Excess outbound traffic can incur regional charges. |
| Snapshots | Optional, billed separately. AWS lists USD 0.05 per stored GB-month. |
| S3 | Disabled by default. Storage, requests and transfer are metered if enabled. |
| Monitoring | Local Compose healthcheck and optional systemd timer. External alert delivery depends on the operator's chosen hook. |

A USD 15 AWS Budget sends an email when actual account spend exceeds the threshold. Budget data can lag and the alert does not cap charges. Check confirmation emails and the budget's account scope. [Lightsail FAQ](https://aws.amazon.com/lightsail/faq/) · [AWS Budgets](https://aws.amazon.com/aws-cost-management/aws-budgets/) · [S3 pricing](https://aws.amazon.com/s3/pricing/)

The default 25 GiB shared quota fits about 2.5 days at a continuous 1 Mbps, before filesystem overhead. Motion recording can extend that period. Measure the actual bitrate and event frequency. The 4G SIM's upload allowance is billed by the carrier and may dominate the project's cost.

Before enabling camera ingress, verify that the filesystem can hold the configured quota while leaving at least 10 GiB available for Ubuntu, Docker images, SQLite and logs. A 40 GB advertised disk is smaller when measured in GiB. Lower the quota if needed. Local alerts fire at 80% and 90% of disk, inodes or estimated recording usage.
