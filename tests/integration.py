#!/usr/bin/env python3
"""Exercise the pinned Compose service using disposable volumes and local ports."""

import base64
import ftplib
import importlib.util
import io
import json
import os
from pathlib import Path
import pwd
import pty
import re
import secrets
import socket
import ssl
import subprocess
import tarfile
import tempfile
import time
import urllib.request


ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("provision", ROOT / "scripts/provision-users.py")
provision = importlib.util.module_from_spec(spec)
spec.loader.exec_module(provision)
QUOTA = 16384
PAYLOAD = b"demo camera recording" * 250


def run(*args, env=None, data=None, capture=False, check=True):
    return subprocess.run(
        args, cwd=ROOT, env=env, input=data, timeout=160,
        check=check, stdout=subprocess.PIPE if capture else None,
    )


def ports():
    # Reserve test ports together so the control and passive ports cannot overlap.
    reserved = []
    try:
        for _ in range(3):
            sock = socket.socket()
            reserved.append(sock)
            sock.bind(("127.0.0.1", 0))
        control, web, sftp = [sock.getsockname()[1] for sock in reserved]
        for base in range(53000, 54000, 4):
            passive = []
            try:
                for port in range(base, base + 4):
                    sock = socket.socket()
                    passive.append(sock)
                    sock.bind(("127.0.0.1", port))
                return control, web, sftp, base, base + 3
            except OSError:
                continue
            finally:
                for sock in passive:
                    sock.close()
        raise RuntimeError("No disposable passive port range is free.")
    finally:
        for sock in reserved:
            sock.close()


def denied(operation):
    try:
        operation()
    except (ftplib.error_perm, ftplib.error_temp):
        return
    raise AssertionError("A forbidden FTP operation unexpectedly succeeded.")


def confirm_operation(script, argument, confirmation, env):
    # Give the script a terminal so its real confirmation path is exercised.
    master, slave = pty.openpty()
    try:
        with subprocess.Popen([script, argument], cwd=ROOT, env=env, stdin=slave) as child:
            os.close(slave)
            slave = None
            os.write(master, (confirmation + "\n").encode())
            if child.wait(timeout=120):
                raise RuntimeError(f"{script} failed")
    finally:
        os.close(master)
        if slave is not None:
            os.close(slave)


def wait_web(port):
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    for _ in range(30):
        try:
            for path in ("/healthz", "/web/admin/login", "/web/client/login"):
                with opener.open(f"http://127.0.0.1:{port}{path}", timeout=3) as response:
                    assert response.status == 200
            return
        except OSError:
            time.sleep(1)
    raise AssertionError("The healthcheck or built-in web interfaces are not reachable.")


def check_ssh_tunnel(web_port, sftp_port, operator_key):
    sshd = Path("/usr/sbin/sshd")
    if not sshd.is_file() or not Path("/run/sshd").is_dir() or os.getuid() == 0:
        print("SKIP: the local SSH forwarding check needs an unprivileged user and OpenSSH server.")
        return

    ssh_port, local_web, local_sftp, _, _ = ports()
    with tempfile.TemporaryDirectory(prefix="camftp-ssh-") as directory:
        tmp = Path(directory)
        name = pwd.getpwuid(os.getuid()).pw_name
        server_key = tmp / "host"
        run("ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-f", str(server_key))
        (tmp / "authorized_keys").write_bytes(operator_key.with_suffix(".pub").read_bytes())
        (tmp / "known_hosts").write_text(
            f"[127.0.0.1]:{ssh_port} {server_key.with_suffix('.pub').read_text()}"
        )
        (tmp / "sshd.conf").write_text(
            f"Port {ssh_port}\n"
            "ListenAddress 127.0.0.1\n"
            f"HostKey {server_key}\n"
            f"PidFile {tmp / 'sshd.pid'}\n"
            f"AuthorizedKeysFile {tmp / 'authorized_keys'}\n"
            f"AllowUsers {name}\n"
            # The disposable server uses a temporary key under /tmp.
            "StrictModes no\n"
            "UsePAM no\n"
            "PasswordAuthentication no\n"
            "KbdInteractiveAuthentication no\n"
            "PermitRootLogin no\n"
            "AllowTcpForwarding local\n"
        )
        with subprocess.Popen([sshd, "-D", "-e", "-f", tmp / "sshd.conf"]) as server:
            try:
                for _ in range(30):
                    try:
                        with socket.create_connection(("127.0.0.1", ssh_port), timeout=1):
                            break
                    except OSError:
                        time.sleep(0.1)
                else:
                    raise AssertionError("The disposable SSH server did not start.")
                with subprocess.Popen(
                    [
                        "ssh", "-F", "/dev/null", "-N", "-p", str(ssh_port),
                        "-o", "BatchMode=yes", "-o", "IdentitiesOnly=yes", "-i", operator_key,
                        "-o", "StrictHostKeyChecking=yes", "-o", "ExitOnForwardFailure=yes",
                        "-o", f"UserKnownHostsFile={tmp / 'known_hosts'}",
                        "-L", f"127.0.0.1:{local_web}:127.0.0.1:{web_port}",
                        "-L", f"127.0.0.1:{local_sftp}:127.0.0.1:{sftp_port}",
                        f"{name}@127.0.0.1",
                    ]
                ) as tunnel:
                    try:
                        wait_web(local_web)
                        with socket.create_connection(("127.0.0.1", local_sftp), timeout=5) as conn:
                            assert conn.recv(512).startswith(b"SSH-2.0-")
                    finally:
                        tunnel.terminate()
            finally:
                server.terminate()
    print("PASS: operator SSH key and local WebAdmin, WebClient and SFTP forwarding.", flush=True)


def download_as_manager(web_port, manager_password):
    root = f"http://127.0.0.1:{web_port}/api/v2/user"
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    basic = base64.b64encode(f"storage-manager:{manager_password}".encode()).decode()
    with opener.open(
        urllib.request.Request(f"{root}/token", headers={"Authorization": f"Basic {basic}"}),
        timeout=5,
    ) as response:
        token = json.load(response)["access_token"]
    with opener.open(
        urllib.request.Request(
            f"{root}/files?path=%2Frecordings%2Fevents%2Fclip.mp4",
            headers={"Authorization": f"Bearer {token}"},
        ),
        timeout=5,
    ) as response:
        return response.read()


def install_test_certificate(tmp, compose):
    cert, key = tmp / "cert.pem", tmp / "key.pem"
    run(
        "openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "1",
        "-subj", "/CN=127.0.0.1", "-addext", "subjectAltName=IP:127.0.0.1",
        "-keyout", str(key), "-out", str(cert), "-quiet", capture=True,
    )
    for path in (cert, key):
        compose(
            "exec", "-T", "sftpgo", "sh", "-ec",
            'umask 077; cat > "/var/lib/sftpgo/runtime/$1"', "sh", path.name,
            data=path.read_bytes(),
        )
    return cert


def exercise(tmp):
    ftp_port, web_port, sftp_port, pasv_start, pasv_end = ports()
    project = f"camftp-test-{secrets.token_hex(4)}"
    env_file = tmp / "test.env"
    env_file.write_text("")
    override = tmp / "admin.yml"
    override.write_text(
        'services:\n'
        '  sftpgo:\n'
        '    environment:\n'
        '      SFTPGO_DATA_PROVIDER__CREATE_DEFAULT_ADMIN: "true"\n'
        '      SFTPGO_DEFAULT_ADMIN_USERNAME: test-admin\n'
        '      SFTPGO_DEFAULT_ADMIN_PASSWORD: "${TEST_ADMIN_PASSWORD:?}"\n'
    )
    admin_password, camera_password, manager_password = (
        f"Aa1!{secrets.token_hex(16)}" for _ in range(3)
    )
    key_path = tmp / "manager"
    run("ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-f", str(key_path))
    env = os.environ | {
        "COMPOSE_PROJECT_NAME": project,
        "COMPOSE_FILE": f"{ROOT / 'docker-compose.yml'}:{override}",
        "CAM_STORAGE_ENV_FILE": str(env_file),
        "TEST_ADMIN_PASSWORD": admin_password,
        "FTP_BIND_IP": "127.0.0.1",
        "FTP_PUBLIC_IP": "127.0.0.1",
        "FTP_PORT": str(ftp_port),
        "PASV_START": str(pasv_start),
        "PASV_END": str(pasv_end),
        "WEB_PORT": str(web_port),
        "SFTP_PORT": str(sftp_port),
        "FTP_TLS_MODE": "0",
        "FTP_CERT_FILE": "",
        "FTP_KEY_FILE": "",
        "CAMERA_QUOTA_BYTES": str(QUOTA),
    }

    def compose(*args, **kwargs):
        return run("docker", "compose", "--env-file", str(env_file), *args, env=env, **kwargs)

    def ftp_login(client, user="camera", password=camera_password):
        client.connect("127.0.0.1", ftp_port, timeout=10)
        client.trust_server_pasv_ipv4_address = True
        client.login(user, password)

    try:
        run("scripts/deploy.sh", env=env)
        wait_web(web_port)
        api = provision.AdminAPI(web_port, "test-admin", admin_password)
        provision.ensure_local_folder(api)
        for user, password, camera in (
            ("camera", camera_password, True), ("storage-manager", manager_password, False)
        ):
            payload = provision.user_payload(
                user, password, QUOTA, camera=camera,
                public_key=None if camera else key_path.with_suffix(".pub").read_text().strip(),
            )
            api.request("POST", "/users", payload)
        assert compose("port", "sftpgo", "8080", capture=True).stdout.strip() == f"127.0.0.1:{web_port}".encode()
        assert compose("port", "sftpgo", "2022", capture=True).stdout.strip() == f"127.0.0.1:{sftp_port}".encode()
        check_ssh_tunnel(web_port, sftp_port, key_path)

        with ftplib.FTP() as client:
            denied(lambda: ftp_login(client, "storage-manager", manager_password))
        with ftplib.FTP() as client:
            ftp_login(client)
            passive_host, passive_port = client.makepasv()
            assert passive_host == "127.0.0.1" and pasv_start <= passive_port <= pasv_end
            denied(lambda: client.storbinary("STOR outside.mp4", io.BytesIO(PAYLOAD)))
            client.cwd("/recordings")
            client.mkd("events")
            client.storbinary("STOR events/clip.mp4", io.BytesIO(PAYLOAD))
            denied(lambda: client.delete("events/clip.mp4"))
            denied(lambda: client.retrbinary("RETR events/clip.mp4", lambda _: None))
            denied(lambda: client.storbinary("STOR events/clip.mp4", io.BytesIO(b"overwrite")))
            denied(lambda: client.storbinary("STOR too-large.mp4", io.BytesIO(b"x" * (QUOTA + 1))))
        print("PASS: PASV, account isolation, upload permissions and shared quota.", flush=True)

        known_hosts = tmp / "known_hosts"
        host_key = compose(
            "exec", "-T", "sftpgo", "cat", "/var/lib/sftpgo/runtime/id_ed25519.pub", capture=True
        ).stdout.decode()
        known_hosts.write_text(f"[127.0.0.1]:{sftp_port} {host_key}")

        def sftp(batch):
            return run(
                "sftp", "-F", "/dev/null", "-P", str(sftp_port), "-i", str(key_path),
                "-o", "IdentitiesOnly=yes", "-o", f"UserKnownHostsFile={known_hosts}",
                "-o", "StrictHostKeyChecking=yes", "-b", "-", "storage-manager@127.0.0.1",
                data=batch.encode(),
            )

        compose("restart", "sftpgo")
        wait_web(web_port)
        sftp(f'get /recordings/events/clip.mp4 "{tmp / "download.mp4"}"\n')
        assert (tmp / "download.mp4").read_bytes() == PAYLOAD
        api = provision.AdminAPI(web_port, "test-admin", admin_password)
        assert api.existing("/users/camera")["username"] == "camera"
        assert download_as_manager(web_port, manager_password) == PAYLOAD
        sftp("rm /recordings/events/clip.mp4\n")
        with ftplib.FTP() as client:
            ftp_login(client)
            client.storbinary("STOR /recordings/persist.mp4", io.BytesIO(b"A" * QUOTA))
        print("PASS: restart persistence, manager SFTP download/delete and quota recovery.", flush=True)

        preview = run("scripts/cleanup.sh", "persist.mp4", env=env, capture=True)
        assert preview.stdout == b"/recordings/persist.mp4\n"
        sftp(f'get /recordings/persist.mp4 "{tmp / "preserved.mp4"}"\n')
        assert (tmp / "preserved.mp4").stat().st_size == QUOTA

        backup = tmp / "state.tar"
        run("scripts/update.sh", str(backup), env=env)
        assert backup.stat().st_mode & 0o777 == 0o600
        with tarfile.open(backup) as tar:
            assert tar.getmember("runtime/sftpgo.db").isfile()
            assert all(name.startswith("runtime") for name in tar.getnames())
        wait_web(web_port)
        api = provision.AdminAPI(web_port, "test-admin", admin_password)
        api.request("POST", "/folders", {"name": "after-backup", "mapped_path": "/srv/sftpgo/data/extra"})
        confirm_operation("scripts/restore-config.sh", str(backup), "RESTORE", env)
        wait_web(web_port)
        api = provision.AdminAPI(web_port, "test-admin", admin_password)
        assert api.existing("/folders/after-backup") is None
        assert api.existing("/users/camera")["username"] == "camera"
        sftp(f'get /recordings/persist.mp4 "{tmp / "restored.mp4"}"\n')
        assert (tmp / "restored.mp4").read_bytes() == b"A" * QUOTA
        print("PASS: cleanup preview, state backup, controlled update and restore.", flush=True)

        with ftplib.FTP() as client:
            denied(lambda: ftp_login(client, "camera", "wrong-test-password"))
        status = run("scripts/status.sh", env=env, capture=True)
        assert re.search(rb"Authentication failures .*: [1-9]", status.stdout), status.stdout
        health = run("scripts/storage-check.sh", env=env, capture=True, check=False)
        assert health.returncode == 1 and b"local recordings" in health.stdout
        print("PASS: listener status, authentication logging and critical storage alert.", flush=True)

        certificate = install_test_certificate(tmp, compose)
        env["FTP_TLS_MODE"] = "1"
        env["FTP_CERT_FILE"] = "/var/lib/sftpgo/runtime/cert.pem"
        env["FTP_KEY_FILE"] = "/var/lib/sftpgo/runtime/key.pem"
        run("scripts/deploy.sh", env=env)
        with ftplib.FTP() as client:
            denied(lambda: ftp_login(client))
        sftp("rm /recordings/persist.mp4\n")
        context = ssl.create_default_context(cafile=str(certificate))
        with ftplib.FTP_TLS(context=context) as client:
            ftp_login(client)
            client.prot_p()
            client.storbinary("STOR /recordings/ftps.mp4", io.BytesIO(PAYLOAD))
        print("PASS: trusted explicit FTPS with encrypted passive transfer.", flush=True)
    finally:
        # These volumes are unique to this run and only contain generated test data.
        compose("down", "--volumes", "--remove-orphans")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="camftp-test-") as directory:
        exercise(Path(directory))
