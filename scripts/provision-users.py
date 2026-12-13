#!/usr/bin/env python3
"""Create the shared recordings folder and the two operator-managed users."""

import argparse
import base64
import getpass
import json
import re
import sys
import urllib.error
import urllib.request
from pathlib import Path


DEFAULT_QUOTA = 25 * 1024**3
RECORDINGS = "/srv/sftpgo/data/recordings"
FOLDER = "recordings"


class APIError(RuntimeError):
    def __init__(self, path, status):
        super().__init__(f"SFTPGo returned HTTP {status} for {path}.")
        self.status = status


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


class AdminAPI:
    def __init__(self, port, username, password, otp=""):
        self.base = f"http://127.0.0.1:{port}/api/v2"
        self.opener = urllib.request.build_opener(
            urllib.request.ProxyHandler({}), NoRedirect()
        )
        basic = base64.b64encode(f"{username}:{password}".encode()).decode("ascii")
        headers = {"Authorization": f"Basic {basic}"}
        if otp:
            headers["X-SFTPGO-OTP"] = otp
        self.token = self.request("GET", "/token", headers=headers)["access_token"]

    def request(self, method, path, body=None, headers=None):
        headers = dict(headers or {})
        if "Authorization" not in headers:
            headers["Authorization"] = f"Bearer {self.token}"
        if body is not None:
            headers["Content-Type"] = "application/json"
        request = urllib.request.Request(
            f"{self.base}{path}",
            data=None if body is None else json.dumps(body).encode(),
            headers=headers,
            method=method,
        )
        try:
            with self.opener.open(request, timeout=15) as response:
                data = response.read()
                return json.loads(data) if data else None
        except urllib.error.HTTPError as error:
            raise APIError(path, error.code) from None

    def existing(self, path):
        try:
            return self.request("GET", path)
        except APIError as error:
            if error.status != 404:
                raise
            return None


def username(value):
    if not re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9_.-]{0,62}", value):
        raise argparse.ArgumentTypeError("Use 1–63 letters, digits, dots, underscores or hyphens.")
    return value


def user_payload(name, password, quota, *, camera, public_key=None, viewer=False, can_delete=False):
    """Build an SFTPGo user. Roles: camera (FTP upload), viewer (WebClient only), manager."""
    if camera:
        permissions = ["list", "upload", "create_dirs"]
        protocols = ["SSH", "HTTP", "DAV"]
    elif viewer:
        permissions = ["list", "download"] + (["delete_files"] if can_delete else [])
        protocols = ["SSH", "FTP", "DAV"]
    else:
        permissions = ["list", "download", "delete_files", "delete_dirs"]
        protocols = ["FTP", "DAV"]
    payload = {
        "status": 1,
        "username": name,
        "password": password,
        "home_dir": f"/srv/sftpgo/data/users/{name}",
        "permissions": {"/": ["list"], "/recordings": permissions},
        "virtual_folders": [
            {
                "name": FOLDER,
                "virtual_path": "/recordings",
                "quota_size": quota,
                "quota_files": 100000,
            }
        ],
        "filters": {"denied_protocols": protocols},
    }
    if camera:
        payload["max_sessions"] = 1
    if viewer:
        # WebClient asks for TOTP enrollment at the first login.
        payload["filters"]["two_factor_protocols"] = ["HTTP"]
    if public_key:
        payload["public_keys"] = [public_key]
    return payload


def ensure_local_folder(api):
    folder = api.existing(f"/folders/{FOLDER}")
    if folder is None:
        api.request("POST", "/folders", {"name": FOLDER, "mapped_path": RECORDINGS})
    elif folder.get("mapped_path") != RECORDINGS or (folder.get("filesystem") or {}).get("provider", 0) != 0:
        raise ValueError(f"The existing {FOLDER!r} folder uses a different backend. Check it in WebAdmin.")


def password_for(name):
    password = getpass.getpass(f"New password for {name}: ")
    if len(password) < 16:
        raise ValueError("Use a unique password of at least 16 characters for each account.")
    if password != getpass.getpass("Confirm password: "):
        raise ValueError("Passwords differ.")
    return password


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--web-port", type=int, default=8088)
    parser.add_argument("--admin", type=username, default="admin")
    parser.add_argument("--admin-otp", action="store_true", help="Prompt for the administrator's MFA code.")
    parser.add_argument("--camera", type=username, default="camera")
    parser.add_argument("--manager", type=username, default="storage-manager")
    parser.add_argument("--manager-key", type=Path, required=True, help="Manager's OpenSSH public key.")
    parser.add_argument("--quota-bytes", type=int, default=DEFAULT_QUOTA)
    parser.add_argument("--viewer", type=username, help="Optional WebClient-only user with mandatory 2FA, e.g. a family member.")
    parser.add_argument("--viewer-can-delete", action="store_true", help="Also let the viewer delete recordings.")
    args = parser.parse_args()
    if not 1024 <= args.web_port <= 65535:
        parser.error("--web-port must be between 1024 and 65535")
    names = [args.camera, args.manager] + ([args.viewer] if args.viewer else [])
    if len(set(names)) != len(names):
        parser.error("camera, manager and viewer usernames must differ")
    if args.viewer_can_delete and not args.viewer:
        parser.error("--viewer-can-delete requires --viewer")
    if not 0 < args.quota_bytes <= 32 * 1024**3:
        parser.error("--quota-bytes must be positive and at most 32 GiB for this layout")

    try:
        pubkey = args.manager_key.read_text().strip()
        if not re.fullmatch(r"(ssh-ed25519|ssh-rsa|ecdsa-sha2-nistp(?:256|384|521)) [A-Za-z0-9+/=]+(?: [^\r\n]*)?", pubkey):
            raise ValueError("Provide one OpenSSH public key line for the manager.")
        admin_password = getpass.getpass("WebAdmin password: ")
        otp = getpass.getpass("WebAdmin MFA code: ") if args.admin_otp else ""
        api = AdminAPI(args.web_port, args.admin, admin_password, otp)
        ensure_local_folder(api)
        accounts = [(args.camera, "camera"), (args.manager, "manager")]
        if args.viewer:
            accounts.append((args.viewer, "viewer"))
        for name, role in accounts:
            if api.existing(f"/users/{name}") is not None:
                print(f"{name} already exists. Review its settings in WebAdmin.")
                continue
            payload = user_payload(
                name, password_for(name), args.quota_bytes,
                camera=role == "camera",
                viewer=role == "viewer",
                can_delete=args.viewer_can_delete,
                public_key=pubkey if role == "manager" else None,
            )
            api.request("POST", "/users", payload)
            print(f"Created {name}.")
    except (APIError, OSError, ValueError, urllib.error.URLError, KeyboardInterrupt) as error:
        sys.exit(f"Provisioning stopped. {error}")


if __name__ == "__main__":
    main()
