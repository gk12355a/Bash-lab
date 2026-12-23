cat << 'EOF' > scan_new_disk.sh
#!/usr/bin/env bash
set -e

echo "==> [1/2] Đang quét lại toàn bộ SCSI host để nhận đĩa mới..."
for host in /sys/class/scsi_host/host*/scan; do
    if [ -f "$host" ]; then
        echo "- - -" | sudo tee "$host" > /dev/null
        echo "✓ Đã quét: $host"
    fi
done

echo -e "\n==> [2/2] Danh sách ổ đĩa hiện tại (lsblk - chỉ hiện disk):"
lsblk -d -o NAME,SIZE,TYPE,TRAN,MODEL

echo -e "\n✓ Hoàn tất quét đĩa mới!"
EOF
chmod +x scan_new_disk.sh
./scan_new_disk.sh
