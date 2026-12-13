# Configure the GENBOLT camera

Confirm the exact model and firmware before deployment. GENBOLT menus and support for FTP, passive transfers and FTPS can differ. Use the camera's own FTP settings with these values:

| Setting | Value |
| --- | --- |
| Server | Lightsail static IPv4 or a DNS name pointing to it |
| Port | 21 |
| Mode | Passive |
| Remote directory | `/recordings` |
| Username | The dedicated camera user, default `camera` |
| Password | The unique camera password set during provisioning |
| Encryption | Explicit FTPS if the firmware supports certificate validation and encrypted data. FTP only where needed for compatibility. |

Use distinct file names per event. The account can list and create directories, and can upload new files under `/recordings`. If firmware requires temporary-file rename or overwrites the same name on every upload, inspect the camera's settings for unique names first. A permission change would require a compatibility and data loss decision.

Carrier NAT typically changes the camera's source IP. Passive mode has the camera connect to the server's data ports. Keep the advertised `FTP_PUBLIC_IP` equal to the attached static IPv4. A successful control login followed by a failed transfer often means a mismatched passive IP, port range or firewall. An ordinary FTP test tool may ignore the PASV address, so test the actual camera.

## Live acceptance

- Verify an event uploads over the SIM with the camera on its own network.
- Download the event from WebClient or tunneled SFTP and verify the complete recording plays.
- Trigger repeated events and verify unique names and successful uploads.
- Verify the SSH tunnel reaches WebAdmin, WebClient and SFTP. The Lightsail firewall should contain only the operator SSH rule and required FTP rules.
- Check disk usage, quota, logs and the budget notification destination. Record the camera model, firmware, bitrate and result in Linear.

For local protocol tests use generated files. For production verification, obtain authorization before deleting any recording.
