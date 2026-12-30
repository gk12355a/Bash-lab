#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${SCRIPT_DIR}/configs"

if [[ "${EUID}" -ne 0 ]]; then
    echo "Lỗi: Vui lòng chạy script này với quyền sudo:"
    echo "  sudo bash $0"
    exit 1
fi

echo "=== [1/4] Cài đặt isc-dhcp-server ==="
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y isc-dhcp-server

echo "=== [2/4] Triển khai cấu hình DHCP Server trên ens33 ==="
install -o root -g root -m 644 "${CONFIG_DIR}/dhcpd.conf" /etc/dhcp/dhcpd.conf
if grep -q '^INTERFACESv4=' /etc/default/isc-dhcp-server; then
    sed -i 's/^INTERFACESv4=.*/INTERFACESv4="ens33"/' /etc/default/isc-dhcp-server
else
    echo 'INTERFACESv4="ens33"' >> /etc/default/isc-dhcp-server
fi
dhcpd -t -cf /etc/dhcp/dhcpd.conf

echo "=== [3/4] Mở Firewall UFW cho DHCP (UDP 67/68) ==="
ufw allow in on ens33 from any port 68 to any port 67 proto udp comment 'DHCP LAN'

echo "=== [4/4] Khởi động isc-dhcp-server ==="
systemctl enable isc-dhcp-server
systemctl restart isc-dhcp-server
systemctl --no-pager --lines=5 status isc-dhcp-server

cat <<'EOF'

Hoàn tất cài đặt DHCP Server!
- DHCP đã cấp DNS Server (Option 6) = 192.168.23.130 và ghim IP .129 cho MAC 00:0c:29:5b:2a:19.
- Không đụng tới zone BIND9 — bạn tự tạo/quản lý domain trên Webmin (Servers -> BIND DNS Server).
- Đảm bảo bạn ĐÃ TẮT DHCP mặc định của VMware trên VMnet8 (Virtual Network Editor).
- Trên các VM client (.128, .129): chạy "sudo dhclient -r ens33 && sudo dhclient ens33" (hoặc reboot).
EOF
