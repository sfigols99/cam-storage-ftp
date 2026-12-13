# Public WebClient over HTTPS

By default, WebAdmin and WebClient are reachable only through the SSH tunnel. This option publishes **WebClient only** at `https://DOMAIN`, so trusted people can browse and download recordings from any browser without a tunnel. WebAdmin, the REST API and SFTP stay loopback-only.

| Port | Purpose |
| --- | --- |
| TCP 443 | WebClient over HTTPS, served by a second SFTPGo binding with WebAdmin, the REST API and OpenAPI disabled |
| TCP 80 | Let's Encrypt HTTP-01 challenges. SFTPGo answers only during issuance and renewal |

The binding accepts only the configured host name. Requests to the raw IP get HTTP 403. SFTPGo's defender bans repeated failed logins, and viewer accounts must enroll in TOTP two-factor authentication at their first login.

## Enable

1. Create a DNS name that points to the static IP. A free [DuckDNS](https://www.duckdns.org) subdomain works: sign in, add a subdomain and set its IP to the static IPv4. Check it with `getent hosts DOMAIN`.
2. On the workstation, set `enable_public_web = true` in `terraform.tfvars`, review the plan and apply it. The plan should add only TCP 80 and 443.
3. On the instance, add the domain and a contact email for Let's Encrypt to `.env`, then deploy:

   ```sh
   PUBLIC_WEB_DOMAIN=cameras-example.duckdns.org
   ACME_EMAIL=you@example.com
   ```

   ```sh
   ./scripts/deploy.sh
   ```

   On the first run, `deploy.sh` requests the certificate with `sftpgo acme run` and then starts the service with the public binding. SFTPGo checks for renewal every 12 hours and renews 30 days before expiry. TCP 80 must stay open for renewals.
4. Open `https://DOMAIN/web/client` and sign in.

## Add a viewer account

With the SSH tunnel open, create a WebClient-only account. By default it can list and download recordings. Add `--viewer-can-delete` to let it delete files.

```sh
./scripts/provision-users.py --manager-key ~/.ssh/cam-storage-manager.pub --viewer dad
```

Existing users are left unchanged. The viewer is prompted to set up an authenticator app at the first login. Once WebClient is public, also require two-factor authentication for the storage manager: in WebAdmin, edit the user and select HTTP under the two-factor authentication protocols.

## Disable

Clear `PUBLIC_WEB_DOMAIN` in `.env`, run `./scripts/deploy.sh`, then set `enable_public_web = false` and apply. The certificate stays in the state volume.
