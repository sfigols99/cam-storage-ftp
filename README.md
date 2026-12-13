# cam-storage-ftp

Store recordings from a GENBOLT 4G camera on one AWS Lightsail instance. SFTPGo Community Edition receives uploads over passive FTP or explicit FTPS and provides WebClient, WebAdmin and key-based SFTP.

The base target is **USD 7/month before taxes** in Frankfurt for 1 GB of RAM, a 40 GB SSD and 2 TB of advertised monthly transfer. SQLite and the recordings live on the instance. The default configuration includes a USD 15 monthly AWS Budget alert. S3 is opt-in. [Costs](docs/costs.md)

## Try it locally

On Linux with Docker Engine, Docker Compose v2 and Python 3:

```sh
cp .env.example .env
chmod 600 .env
./scripts/deploy.sh
./scripts/status.sh
```

Open [WebAdmin](http://127.0.0.1:8088/web/admin) to set the first administrator password. Create a separate key for the storage manager, then provision the two user accounts.

```sh
ssh-keygen -t ed25519 -f ~/.ssh/cam-storage-manager
./scripts/provision-users.py --manager-key ~/.ssh/cam-storage-manager.pub
```

Use FTP on `127.0.0.1:2121` with passive mode and the camera user. Upload to `/recordings`. Sign in as the storage manager at [WebClient](http://127.0.0.1:8088/web/client) to download or delete files, or use SFTP on TCP 2222 with the manager's key. Local ports are configurable in `.env`.

Run `make check`, `make infra-check` (OpenTofu) and `make local-test` (Docker, Python, OpenSSH and OpenSSL). The test suite creates isolated local containers and uses generated data. [Validation](docs/validation.md)

## Deploy and operate

1. Check the [AWS deployment guide](docs/deployment.md) for credentials, the Frankfurt bundle and blueprint, and the reviewed infrastructure plan.
2. Set up the [camera](docs/camera-setup.md) and confirm its firmware supports passive FTP. Use FTPS if the camera can verify the server certificate and encrypt the data connection.
3. Use the SSH tunnel for [administrative access](docs/security.md), and follow the [maintenance guide](docs/maintenance.md) for monitoring, cleanup, backups and updates.
4. Optionally publish WebClient over HTTPS so others can download recordings without a tunnel. [Public WebClient](docs/public-web.md)
5. Consider [S3 migration](docs/object-storage.md) if local disk capacity becomes insufficient. Review added storage and request charges first.

The AWS deployment and the physical GENBOLT acceptance test require operator access. Export the recordings and configuration before any authorized destruction. [Safe destruction](docs/deployment.md#safe-destruction)

[Architecture](docs/architecture.md) · [Requirements](docs/requirements.md) · [Linear project](https://linear.app/sergi-figols-ors/project/cam-storage-ftp-492093d2ec2b)

MIT licensed project code. SFTPGo and other dependencies retain their own licenses.
