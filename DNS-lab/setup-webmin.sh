#!/usr/bin/env bash
set -euo pipefail

LAN_SUBNET="192.168.23.0/24"
SERVER_IP="192.168.23.130"
REPO_SCRIPT="/tmp/webmin-setup-repo.sh"

if [[ "${EUID}" -ne 0 ]]; then
    echo "Lỗi: Vui lòng chạy script này với quyền sudo:"
    echo "  sudo bash $0"
    exit 1
fi

echo "=== [1/4] Tải và thiết lập repository chính thức của Webmin ==="
curl -fsSL -o "${REPO_SCRIPT}" https://raw.githubusercontent.com/webmin/webmin/master/webmin-setup-repo.sh
sh "${REPO_SCRIPT}" --force
rm -f "${REPO_SCRIPT}"

echo "=== [2/4] Cài đặt Webmin ==="
export DEBIAN_FRONTEND=noninteractive
apt-get install -y --install-recommends webmin

echo "=== [3/4] Mở Firewall UFW cho Webmin (cổng 10000/tcp từ mạng LAN) ==="
ufw allow from "${LAN_SUBNET}" to any port 10000 proto tcp comment 'Webmin LAN'
ufw status verbose

echo "=== [4/4] Kiểm tra trạng thái Webmin ==="
systemctl enable --now webmin
systemctl --no-pager --lines=5 status webmin

cat <<EOF

Hoàn tất!
- Truy cập Webmin tại: https://${SERVER_IP}:10000
  (Trình duyệt sẽ cảnh báo chứng chỉ self-signed — chọn Advanced -> Proceed)
- Đăng nhập bằng tài khoản Linux có quyền sudo (ví dụ: dtkien5) và mật khẩu của bạn.
- Quản lý DNS:   Servers -> BIND DNS Server
- Quản lý DHCP:  Servers -> DHCP Server
EOF
