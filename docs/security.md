# Access and credentials

Plain FTP sends credentials and recordings without encryption. Anyone able to observe that traffic can read and potentially reuse it. Give the camera a unique password and only the upload rights it needs. Keep public FTP off until setup is complete. Restrict its IPv4 source ranges if the carrier provides a documented range. With a changing IP, a narrowly scoped account and SFTPGo's defender reduce exposure. A shared carrier NAT might temporarily affect multiple connections if it is banned.

## Operator access

SSH uses an imported public key and a restricted operator IPv4 CIDR. Cloud-init disables password, keyboard-interactive and direct root login. The Ubuntu operator has sudo access and Docker group membership, so protect the operator's private key accordingly.

Access WebAdmin and WebClient at `http://127.0.0.1:8088` through the [SSH tunnel](deployment.md#start-the-application). Administer users in WebAdmin. Use WebClient or SFTP as the storage manager to access recordings. SFTP uses only public keys. WebClient can optionally be published over HTTPS with WebAdmin kept tunnel-only. [Public WebClient](public-web.md)

Verify the SFTP host fingerprint before trusting it outside the test environment. On the Lightsail host, run this from the Compose checkout:

```sh
docker compose exec -T sftpgo cat /var/lib/sftpgo/runtime/id_ed25519.pub | ssh-keygen -lf -
```

Compare it with the key shown by `sftp -P 2222 -i ~/.ssh/cam-storage-manager storage-manager@127.0.0.1` through the tunnel. Keep per-server known-host entries when administering multiple instances.

Store AWS credentials in the AWS credential provider, and create application passwords in WebAdmin or the provisioning script. Private keys, state and backups stay outside Git. Set local file permissions to 0600. Verify the AWS instance configuration with `sudo sshd -T` and the Lightsail IPv4 firewall from the operator account. The instance uses IPv4 only.

## Enable explicit FTPS

Get a certificate and matching key for the name the camera uses. Check that the camera trusts the certificate chain and uses encrypted data connections. A DNS name can cost extra if you need to register one.

Stage the files into persistent state from the host checkout:

```sh
docker compose exec -T sftpgo sh -ec 'umask 077; cat > /var/lib/sftpgo/runtime/ftp-cert.pem' < /secure/fullchain.pem
docker compose exec -T sftpgo sh -ec 'umask 077; cat > /var/lib/sftpgo/runtime/ftp-key.pem' < /secure/privkey.pem
```

Set `FTP_TLS_MODE=1`, `FTP_CERT_FILE=/var/lib/sftpgo/runtime/ftp-cert.pem` and `FTP_KEY_FILE=/var/lib/sftpgo/runtime/ftp-key.pem` in `.env`. Run `./scripts/deploy.sh` during a maintenance window, then test login and a full passive upload. Port 21 and the passive range stay the same. Mode 1 requires TLS for the control and data connections. Repeat the staging and redeploy before certificate expiry.
