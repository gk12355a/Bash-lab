#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ZONE_FILE="/etc/bind/zones/db.labdns.arch"
NAMED_LOCAL="/etc/bind/named.conf.local"
LABDNS2_FILE="/var/lib/bind/labdns2.arch.hosts"
BACKUP_DIR="/var/backups/bind9-fix-$(date +%Y%m%d-%H%M%S)"
REMOVE_LABDNS2=0

for arg in "$@"; do
    case "${arg}" in
        --remove-labdns2)
            REMOVE_LABDNS2=1
            ;;
        -h|--help)
            cat <<EOF
Cách dùng: sudo bash $0 [--remove-labdns2]

Mặc định:
  - Sao lưu ${ZONE_FILE} vào /var/backups/bind9-fix-<timestamp>/
  - Sửa lại SOA, NS và www CNAME trong db.labdns.arch về đúng labdns.arch.
  - Tăng Serial lên 2026123006 (cao hơn 2026123005 hiện tại trên .130)
  - Kiểm tra cú pháp bằng named-checkconf / named-checkzone và rndc reload

Tùy chọn:
  --remove-labdns2   Xóa luôn khai báo zone labdns2.arch trong named.conf.local
                     và file ${LABDNS2_FILE} (có sao lưu trước khi xóa).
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

echo "=== [1/4] Sao lưu cấu hình hiện tại vào ${BACKUP_DIR} ==="
mkdir -p "${BACKUP_DIR}"
[[ -f "${ZONE_FILE}" ]] && cp -a "${ZONE_FILE}" "${BACKUP_DIR}/"
[[ -f "${NAMED_LOCAL}" ]] && cp -a "${NAMED_LOCAL}" "${BACKUP_DIR}/"
[[ -f "${LABDNS2_FILE}" ]] && cp -a "${LABDNS2_FILE}" "${BACKUP_DIR}/"

echo "=== [2/4] Ghi lại db.labdns.arch chuẩn (Serial 2026123006) ==="
cat <<'EOF' > "${ZONE_FILE}"
$TTL    86400
@       IN      SOA     ns1.labdns.arch. admin.labdns.arch. (
                        2026123006      ; Serial (YYYYMMDDNN - cao hơn 2026123005)
                        3600            ; Refresh (1 giờ)
                        1800            ; Retry (30 phút)
                        604800          ; Expire (7 ngày)
                        86400 )         ; Negative Cache TTL (1 ngày)

; Nameserver chính
@       IN      NS      ns1.labdns.arch.

; DNS + DHCP Server (.130)
ns1     IN      A       192.168.23.130

; Nginx Web Server (.129)
@       IN      A       192.168.23.129
www     IN      CNAME   labdns.arch.
EOF
chown root:bind "${ZONE_FILE}"
chmod 644 "${ZONE_FILE}"

if [[ "${REMOVE_LABDNS2}" -eq 1 ]]; then
    echo "=== [2b] Xóa zone labdns2.arch khỏi ${NAMED_LOCAL} ==="
    python3 - "${NAMED_LOCAL}" <<'PY'
import re, sys
path = sys.argv[1]
with open(path, "r", encoding="utf-8") as f:
    text = f.read()
updated = re.sub(
    r'\n*zone\s+"labdns2\.arch"[^\{]*\{[^}]*\};\s*',
    '\n',
    text,
    flags=re.MULTILINE,
)
with open(path, "w", encoding="utf-8") as f:
    f.write(updated.strip() + "\n")
PY
    rm -f "${LABDNS2_FILE}"
fi

echo "=== [3/4] Kiểm tra cú pháp và reload BIND9 ==="
named-checkconf
named-checkzone labdns.arch "${ZONE_FILE}"
rndc reload

echo "=== [4/4] Kiểm tra phân giải sau khi sửa ==="
echo "SOA labdns.arch:  $(dig @127.0.0.1 labdns.arch SOA +short)"
echo "NS  labdns.arch:  $(dig @127.0.0.1 labdns.arch NS +short | tr '\n' ' ')"
echo "A   labdns.arch:  $(dig @127.0.0.1 labdns.arch A +short)"
echo "A   www.labdns.arch: $(dig @127.0.0.1 www.labdns.arch A +short | tr '\n' ' ')"
if [[ "${REMOVE_LABDNS2}" -eq 1 ]]; then
    echo "A   labdns2.arch (kỳ vọng rỗng): $(dig @127.0.0.1 labdns2.arch A +short)"
fi

echo ""
echo "Hoàn tất! Bản sao lưu nằm tại: ${BACKUP_DIR}"
