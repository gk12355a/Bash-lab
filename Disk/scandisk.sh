#!/usr/bin/env bash

# chỉ dùng để mở rộng dung lượng một đĩa đã tồn tại
set -e

DISK="sdb"

echo "==> [1/3] Đang gửi tín hiệu rescan ổ đĩa /dev/${DISK}..."
if [ -f "/sys/class/block/${DISK}/device/rescan" ]; then
    echo 1 | sudo tee "/sys/class/block/${DISK}/device/rescan" > /dev/null
    echo "✓ Đã gửi lệnh rescan thành công."
else
    echo "✗ Không tìm thấy device /sys/class/block/${DISK}/device/rescan"
    exit 1
fi

echo "==> [2/3] Cập nhật dung lượng Physical Volume..."
sudo pvresize "/dev/${DISK}"

echo "==> [3/3] Trạng thái dung lượng mới:"
echo "--- Kích thước Disk (lsblk) ---"
lsblk "/dev/${DISK}"

echo -e "\n--- Thông tin Volume Group (vgs) ---"
vgs

echo -e "\n✓ Hoàn tất mở rộng ổ đĩa!"
