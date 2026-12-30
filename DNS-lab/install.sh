#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${SCRIPT_DIR}/configs"
BACKUP_DIR="/var/backups/bind9-setup-$(date +%Y%m%d-%H%M%S)"
LAN_SUBNET="192.168.23.0/24"
SERVER_IP="192.168.23.130"

if [[ "${EUID}" -ne 0 ]]; then
    echo "Lỗi: Vui lòng chạy script này với quyền sudo:"
    echo "  sudo bash $0"
    exit 1
fi

echo "=== [1/7] Cài đặt BIND9, công cụ kiểm tra DNS và UFW ==="
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y bind9 bind9utils dnsutils ufw

echo "=== [2/7] Sao lưu cấu hình cũ vào ${BACKUP_DIR} ==="
mkdir -p "${BACKUP_DIR}"
cp -a /etc/bind "${BACKUP_DIR}/etc-bind"
cp -a /etc/default/named "${BACKUP_DIR}/default-named" 2>/dev/null || true
if [[ -e /etc/systemd/resolved.conf ]]; then
    cp -a /etc/systemd/resolved.conf "${BACKUP_DIR}/resolved.conf"
fi
if [[ -L /etc/resolv.conf ]]; then
    readlink -f /etc/resolv.conf > "${BACKUP_DIR}/resolv.conf.symlink"
elif [[ -f /etc/resolv.conf ]]; then
    cp -a /etc/resolv.conf "${BACKUP_DIR}/resolv.conf"
fi

echo "=== [3/7] Triển khai cấu hình BIND9 cơ bản (chưa tạo zone riêng) ==="
mkdir -p /etc/bind/zones
install -o root -g bind -m 644 "${CONFIG_DIR}/named.conf.options" /etc/bind/named.conf.options
install -o root -g bind -m 644 "${CONFIG_DIR}/named.conf.local" /etc/bind/named.conf.local

# Tạo thư mục log phù hợp quyền AppArmor trên Ubuntu 24.04
mkdir -p /var/log/named
chown bind:bind /var/log/named
chmod 750 /var/log/named

# Chạy BIND9 chỉ với IPv4 để tránh cảnh báo IPv6 không khả dụng
if [[ -f /etc/default/named ]]; then
    if grep -q '^OPTIONS=' /etc/default/named; then
        sed -i 's/^OPTIONS=.*/OPTIONS="-u bind -4"/' /etc/default/named
    else
        echo 'OPTIONS="-u bind -4"' >> /etc/default/named
    fi
fi

echo "=== [4/7] Kiểm tra cú pháp BIND9 ==="
named-checkconf

echo "=== [5/7] Tắt DNSStubListener của systemd-resolved và khởi động BIND9 ==="
mkdir -p /etc/systemd/resolved.conf.d
install -o root -g root -m 644 "${CONFIG_DIR}/99-disable-stub.conf" /etc/systemd/resolved.conf.d/99-disable-stub.conf
systemctl restart systemd-resolved

systemctl enable named
systemctl restart named

rm -f /etc/resolv.conf
cat <<'EOF' > /etc/resolv.conf
nameserver 127.0.0.1
options edns0 trust-ad
EOF
chmod 644 /etc/resolv.conf

echo "=== [6/7] Cấu hình Firewall (UFW) ==="
ufw allow 22/tcp comment 'SSH'
ufw allow from "${LAN_SUBNET}" to any port 53 proto tcp comment 'DNS LAN TCP'
ufw allow from "${LAN_SUBNET}" to any port 53 proto udp comment 'DNS LAN UDP'
ufw --force enable
ufw status verbose

echo "=== [7/7] Kiểm tra hoạt động BIND9 ==="
echo "--- Service status ---"
systemctl --no-pager --lines=5 status named

echo "--- External forwarding (google.com) ---"
dig @"${SERVER_IP}" google.com +short | head -n 3

echo "--- Query log check ---"
ls -la /var/log/named/

cat <<EOF

Hoàn tất cài đặt BIND9 cơ bản!
- Chưa tạo zone nội bộ nào — bạn sẽ tự thêm domain/zone trên Webmin sau (Servers -> BIND DNS Server).
- Bản sao lưu cấu hình cũ: ${BACKUP_DIR}
- Log truy vấn DNS: /var/log/named/query.log
- Bước tiếp theo (nếu cần):
    sudo bash ${SCRIPT_DIR}/setup-dhcp.sh
    sudo bash ${SCRIPT_DIR}/setup-webmin.sh
EOF
