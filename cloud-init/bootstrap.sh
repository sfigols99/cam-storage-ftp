#!/bin/sh
# Lightsail launch script. Lightsail appends user_data to its own /bin/sh
# script, so #cloud-config is not processed. Keep this POSIX sh and idempotent.
set -eu

export DEBIAN_FRONTEND=noninteractive
apt_get() {
  apt-get -o DPkg::Lock::Timeout=600 "$@"
}

apt_get update
apt_get install -y docker.io docker-compose-v2 unattended-upgrades python3 make git

umask 022
cat > /etc/ssh/sshd_config.d/00-camera-storage.conf <<'EOF'
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
PubkeyAuthentication yes
AllowTcpForwarding local
GatewayPorts no
X11Forwarding no
EOF
chmod 0644 /etc/ssh/sshd_config.d/00-camera-storage.conf

cat > /etc/apt/apt.conf.d/20auto-upgrades <<'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
EOF
chmod 0644 /etc/apt/apt.conf.d/20auto-upgrades

systemctl enable --now docker.service
usermod -aG docker ubuntu

/usr/sbin/sshd -t
systemctl reload ssh.service
