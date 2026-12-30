#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${SCRIPT_DIR}/configs"

if [[ "${EUID}" -ne 0 ]]; then
    echo "Lỗi: Vui lòng chạy script này với quyền sudo:"
    echo "  sudo bash $0"
    exit 1
fi

echo "=== [1/5] Cài đặt isc-dhcp-server ==="
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y isc-dhcp-server

echo "=== [2/5] Cập nhật zone BIND9 (trỏ labdns.arch -> 192.168.23.129) ==="
install -o root -g bind -m 644 "${CONFIG_DIR}/db.labdns.arch" /etc/bind/zones/db.labdns.arch
install -o root -g bind -m 644 "${CONFIG_DIR}/db.192.168.23" /etc/bind/zones/db.192.168.23
named-checkzone labdns.arch /etc/bind/zones/db.labdns.arch
named-checkzone 23.168.192.in-addr.arpa /etc/bind/zones/db.192.168.23
rndc reload

echo "=== [3/5] Triển khai cấu hình DHCP Server trên ens33 ==="
install -o root -g root -m 644 "${CONFIG_DIR}/dhcpd.conf" /etc/dhcp/dhcpd.conf
if grep -q '^INTERFACESv4=' /etc/default/isc-dhcp-server; then
    sed -i 's/^INTERFACESv4=.*/INTERFACESv4="ens33"/' /etc/default/isc-dhcp-server
else
    echo 'INTERFACESv4="ens33"' >> /etc/default/isc-dhcp-server
fi
dhcpd -t -cf /etc/dhcp/dhcpd.conf

echo "=== [4/5] Mở Firewall UFW cho DHCP (UDP 67/68) ==="
ufw allow in on ens33 from any port 68 to any port 67 proto udp comment 'DHCP LAN'

echo "=== [5/5] Khởi động isc-dhcp-server ==="
systemctl enable isc-dhcp-server
systemctl restart isc-dhcp-server
systemctl --no-pager --lines=5 status isc-dhcp-server

cat <<'EOF'

Hoàn tất!
1. Hãy đảm bảo bạn ĐÃ TẮT DHCP mặc định của VMware trên VMnet8
   (Virtual Network Editor -> bỏ tích "Use local DHCP service to distribute IP address to VMs").
2. Kiểm tra trên server client (.128) — KHÔNG cần sửa /etc/hosts hay /etc/resolv.conf:
     sudo dhclient -r ens33 && sudo dhclient ens33
     (hoặc: sudo netplan apply / reboot VM)
     resolvectl status
     dig labdns.arch +short     # phải trả về 192.168.23.129
     curl http://labdns.arch    # truy cập Nginx trên .129
EOF
