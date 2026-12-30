#!/usr/bin/env bash
set -euo pipefail

LAN_SUBNET="192.168.23.0/24"
PURGE_PACKAGES=0

for arg in "$@"; do
    case "${arg}" in
        --purge-packages)
            PURGE_PACKAGES=1
            ;;
        -h|--help)
            cat <<EOF
Cách dùng: sudo bash $0 [--purge-packages]

Mặc định (an toàn, giữ nguyên gói đã cài và bản backup trong /var/backups/):
  1. Dừng và tắt khởi động cùng hệ thống: isc-dhcp-server, named, webmin
  2. Gỡ drop-in 99-disable-stub.conf, khởi động lại systemd-resolved
  3. Khôi phục symlink /etc/resolv.conf -> /run/systemd/resolve/stub-resolv.conf
  4. Xóa các rule UFW của DNS (53), DHCP (67/68), Webmin (10000) — GIỮ NGUYÊN SSH (22/tcp)

Tùy chọn:
  --purge-packages   Gỡ cài đặt luôn bind9, isc-dhcp-server, webmin và dọn thư mục
                     /etc/bind/zones, /var/log/named, /var/lib/bind/labdns2.arch.hosts
                     (KHÔNG xóa /var/backups/bind9-setup-*).
EOF
            exit 0
            ;;
        *)
            echo "Lỗi: Tham số không hợp lệ: ${arg} (dùng --help để xem hướng dẫn)"
            exit 1
            ;;
    esac
done

if [[ "${EUID}" -ne 0 ]]; then
    echo "Lỗi: Vui lòng chạy script này với quyền sudo:"
    echo "  sudo bash $0"
    exit 1
fi

echo "=== [1/5] Dừng và vô hiệu hóa dịch vụ lab ==="
for svc in isc-dhcp-server named webmin; do
    if systemctl list-unit-files "${svc}.service" >/dev/null 2>&1; then
        systemctl disable --now "${svc}" 2>/dev/null || true
        echo "  - Đã dừng/tắt: ${svc}"
    fi
done

echo "=== [2/5] Khôi phục systemd-resolved và /etc/resolv.conf ==="
rm -f /etc/systemd/resolved.conf.d/99-disable-stub.conf
systemctl restart systemd-resolved
ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf

echo "=== [3/5] Dọn rule Firewall UFW (giữ nguyên SSH 22/tcp) ==="
if command -v ufw >/dev/null 2>&1; then
    ufw --force delete allow from "${LAN_SUBNET}" to any port 53 proto tcp 2>/dev/null || true
    ufw --force delete allow from "${LAN_SUBNET}" to any port 53 proto udp 2>/dev/null || true
    ufw --force delete allow in on ens33 from any port 68 to any port 67 proto udp 2>/dev/null || true
    ufw --force delete allow from "${LAN_SUBNET}" to any port 10000 proto tcp 2>/dev/null || true
    ufw status verbose || true
fi

if [[ "${PURGE_PACKAGES}" -eq 1 ]]; then
    echo "=== [4/5] Gỡ cài đặt gói bind9, isc-dhcp-server, webmin và dọn dữ liệu ==="
    export DEBIAN_FRONTEND=noninteractive
    apt-get purge -y bind9 isc-dhcp-server webmin || true
    apt-get autoremove -y || true
    rm -rf /etc/bind/zones /var/log/named /var/lib/bind/labdns2.arch.hosts
    rm -f /etc/apt/sources.list.d/webmin*.list /usr/share/keyrings/*webmin* 2>/dev/null || true
else
    echo "=== [4/5] Bỏ qua gỡ gói (dùng --purge-packages nếu muốn xóa hẳn) ==="
fi

echo "=== [5/5] Kiểm tra sau khi dọn dẹp ==="
echo "--- /etc/resolv.conf ---"
ls -la /etc/resolv.conf
echo "--- Cổng 53/67/10000 còn lắng nghe (kỳ vọng chỉ còn systemd-resolved trên 127.0.0.53/54) ---"
ss -tulnp | grep -E ':(53|67|10000)\b' || echo "  (không còn tiến trình nào lắng nghe)"
echo "--- Các bản backup được giữ nguyên ---"
ls -d /var/backups/bind9-* 2>/dev/null || echo "  (không tìm thấy)"

cat <<'EOF'

Hoàn tất dọn dẹp!
Lưu ý trên máy host VMware (nếu muốn quay về mạng NAT mặc định):
  - Virtual Network Editor -> VMnet8 -> tích lại "Use local DHCP service to distribute IP address to VMs".
  - Trên các VM client (.128, .129): chạy "sudo dhclient -r ens33 && sudo dhclient ens33" hoặc reboot.
EOF
