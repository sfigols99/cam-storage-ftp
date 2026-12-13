# Deploy to AWS Lightsail

Run OpenTofu and AWS CLI v2 on your workstation. Use an AWS IAM Identity Center profile or other short-lived credentials with permission to manage the Lightsail instance, key, IP and firewall and to manage the account's AWS Budget. Optional S3 provisioning needs additional bucket permissions. Avoid using the AWS root account. Keep the local state, plans and `.tfvars` on a private filesystem with restricted permissions.

## Choose the AWS profile, region and zone

Copy the example and edit the operator IPv4 CIDR, public key path and budget email.

```sh
umask 077
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
```

Set the name of your AWS CLI profile and the deployment location in `terraform/terraform.tfvars`:

```hcl
aws_profile       = "your-lightsail-profile"
region            = "eu-central-1"
availability_zone = "eu-central-1a"
```

If you prefer environment variables, leave those settings out of `terraform.tfvars` and export them before running OpenTofu:

```sh
export TF_VAR_aws_profile=your-lightsail-profile
export TF_VAR_region=eu-central-1
export TF_VAR_availability_zone=eu-central-1a
```

Values in `terraform.tfvars` take precedence over `TF_VAR_*` values. If you omit `aws_profile` from both, OpenTofu uses the normal AWS credential chain, which supports `AWS_PROFILE`. Keep credentials in the AWS credential provider. Frankfurt is the default location. If you change regions, select an availability zone in that region and confirm the local bundle pricing.

## Create the remote state bucket

OpenTofu keeps its state in a private S3 bucket and locks it with a lock file in the same bucket (`use_lockfile`), so no DynamoDB table is needed. The state is a few KB and costs well under USD 0.01/month. Create the bucket once, outside this configuration, with an identity that can create buckets:

```sh
account_id=$(aws sts get-caller-identity --query Account --output text)
state_bucket="cam-storage-ftp-tfstate-$account_id"
aws s3api create-bucket --bucket "$state_bucket" --region eu-central-1 \
  --create-bucket-configuration LocationConstraint=eu-central-1
aws s3api put-public-access-block --bucket "$state_bucket" \
  --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
aws s3api put-bucket-versioning --bucket "$state_bucket" --versioning-configuration Status=Enabled
aws s3api put-bucket-encryption --bucket "$state_bucket" \
  --server-side-encryption-configuration '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'

cp terraform/backend.s3.tfbackend.example terraform/backend.s3.tfbackend
# Edit the bucket name and profile.
```

The state contains the budget email and instance details. Keep the bucket private and do not reuse the optional recordings bucket. CI and `make infra-check` run `init -backend=false` and do not need AWS access.

## Check availability and prepare the plan

Use the same profile and region for these read-only AWS CLI checks.

```sh
export AWS_PROFILE=your-lightsail-profile
lightsail_region=eu-central-1
aws sts get-caller-identity --region "$lightsail_region"
aws lightsail get-bundles --region "$lightsail_region" \
  --query 'bundles[?bundleId==`micro_3_0`].{id:bundleId,price:price,ram:ramSizeInGb,disk:diskSizeInGb,transfer:transferPerMonthInGb}'
aws lightsail get-blueprints --region "$lightsail_region" \
  --query 'blueprints[?blueprintId==`ubuntu_24_04`].{id:blueprintId,name:name,active:isActive}'
aws lightsail get-regions --region "$lightsail_region" --include-availability-zones \
  --query "regions[?name=='$lightsail_region'].availabilityZones[].zoneName"

ssh-keygen -t rsa -b 3072 -f ~/.ssh/cam-storage-lightsail
tofu -chdir=terraform init -backend-config=backend.s3.tfbackend
tofu -chdir=terraform plan -out=camera.plan
tofu -chdir=terraform show camera.plan
```

The initial plan includes the imported public key, one instance, its static IP and attachment, the SSH firewall rule and a budget. A read-only region check must return an active Ubuntu 24.04 blueprint and the expected bundle. The AWS Budget is account-wide. Key import uses the public key only.

Review the plan and receive explicit authorization before running `tofu -chdir=terraform apply camera.plan`. After an authorized apply, connect with `ssh -i ~/.ssh/cam-storage-lightsail ubuntu@STATIC_IP`. Verify the server host key before trusting it. Check `cloud-init status --wait` and reconnect after cloud-init to pick up the Docker group membership.

## Start the application

Run these commands as the operator on the instance:

```sh
sudo install -d -o ubuntu -g ubuntu -m 750 /opt/cam-storage-ftp
git clone https://github.com/sfigols99/cam-storage-ftp.git /opt/cam-storage-ftp
cd /opt/cam-storage-ftp
cp .env.example .env
chmod 600 .env
```

Set `FTP_BIND_IP=0.0.0.0`, `FTP_PUBLIC_IP=STATIC_IP` and `FTP_PORT=21` in `.env`. Keep `PASV_START` and `PASV_END` aligned with OpenTofu. Both TCP bindings use the same range. Administrative ports stay on loopback. Assign an initial quota after checking available disk space.

```sh
df -h /var/lib/docker
./scripts/deploy.sh
./scripts/status.sh
```

From your workstation, open the SSH tunnel using the instance key. Use the output from `tofu -chdir=terraform output -raw admin_tunnel` for the IP and default ports.

```sh
ssh -i ~/.ssh/cam-storage-lightsail -N -o ExitOnForwardFailure=yes \
  -L 127.0.0.1:8088:127.0.0.1:8088 \
  -L 127.0.0.1:2222:127.0.0.1:2222 ubuntu@STATIC_IP
```

Create the first administrator at [WebAdmin](http://127.0.0.1:8088/web/admin). Run `./scripts/provision-users.py --manager-key ~/.ssh/cam-storage-manager.pub` on the workstation with the tunnel open. Pass `--quota-bytes` with the same value as `CAMERA_QUOTA_BYTES` if you changed the default. Generate the manager key locally if needed. The script prompts privately for passwords and preserves existing users. The manager uses their password for WebClient and their SSH key for SFTP.

Once ready, set `enable_ftp_ingress = true` in `terraform.tfvars` and review a new plan. Apply only after authorization. Validate the first upload from the camera's actual cellular connection. [Camera settings and acceptance](camera-setup.md)

On a real deployment, keep using the same Compose project directory and name. Changing either can make Docker create new, empty volumes.

## Safe destruction

1. Pause the camera or close FTP ingress during the maintenance window. Export selected recordings and make an off-host state backup. Verify downloads and test the backup in a disposable local Compose project.
2. Inventory manually created snapshots, detached IPs and optional buckets. Export objects before emptying a bucket. S3 refuses automatic deletion of a nonempty bucket.
3. After the owner authorizes permanent deletion, remove the instance's `prevent_destroy` guard locally and review `tofu -chdir=terraform plan -destroy`. Confirm the plan refers to the intended account, region and resources.
4. Destroy only with the approved plan. The instance SSD and any remaining local data are lost. Verify that manually retained AWS storage and IPs match what you intend to keep paying for.
