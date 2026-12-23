```mermaid
flowchart LR
  subgraph Physical
    sdb[(/dev/sdb)]
    sdc[(/dev/sdc)]
  end
  subgraph LVM
    PV1[PV /dev/sdb]
    PV2[PV /dev/sdc]
    VG[VG: vgdata]
    LVdata[LV: lvdata]
    LVthin[thin-pool: poolthin]
  end
  sdb --> PV1 --> VG --> LVdata
  sdc --> PV2 --> VG --> LVthin
```

# Prepare
Máy Ubuntu có quyền sudo.

Kiểm tra thiết bị đĩa trống (sẽ dùng cho LVM):
```
lsblk -o NAME,SIZE,TYPE,MOUNTPOINT
sudo fdisk -l | less
```

LVM tools:
```
sudo apt update && sudo apt install -y lvm2 xfsprogs
sudo systemctl enable --now lvm2-lvmetad.service 2>/dev/null || true
```

# Lab 1 : Gắn thêm disk, thao tác với disk mới như nào?
Mục tiêu: Tạo logical volume 10 GiB, format xfs, mount vào /data.

Bối cảnh: VM được gắn thêm một disk mới.

Bước làm

Tạo PV (Physical Volume) trên đĩa trống
```
sudo pvcreate /dev/sdb
```

Ý nghĩa: Gắn nhãn LVM cho đĩa.

Tạo VG (Volume Group) tên vgdata
```
sudo vgcreate vgdata /dev/sdb
```

Ý nghĩa: Gom PV vào một “pool” dung lượng.

Tạo LV (Logical Volume) 20GiB tên lvdata
```
sudo lvcreate -L 20G -n lvdata vgdata
```

Ý nghĩa: Cấp phát 20GiB từ VG.

Format xfs và mount
```
sudo mkfs.xfs /dev/vgdata/lvdata
sudo mkdir -p /data
sudo mount /dev/vgdata/lvdata /data
df -h /data
```

Ý nghĩa: Tạo FS và gắn vào cây thư mục.

Tự động mount khi reboot (ghi fstab)
```
UUID=$(blkid -s UUID -o value /dev/vgdata/lvdata)
echo "UUID=$UUID /data xfs defaults 0 0" | sudo tee -a /etc/fstab
```

Kiểm tra
```
sudo pvs; sudo vgs; sudo lvs
```

```
sudo rsync -aH --delete --info=progress2 /var/www/html/ubuntu/ /data/ubuntu/
sudo mv /var/www/html/ubuntu /var/www/html/ubuntu.old
sudo ln -s /data/ubuntu /var/www/html/ubuntu
sudo chown -R apt-mirror:apt-mirror /data/ubuntu
```

# Lab 2 : Mở rộng thêm capacity cho /data
Mục tiêu: Thêm đĩa /dev/sdc, mở rộng /data thêm 15 GiB không downtime (ext4/xfs đều được).

Bước làm

Thêm đĩa vào VM → trong OS “rescan” SCSI (tùy hypervisor có thể bỏ qua):
```
echo "- - -" | sudo tee /sys/class/scsi_host/host*/scan > /dev/null
lsblk
```

Thêm PV mới
```
sudo pvcreate /dev/sdc
```

Mở rộng VG để nhận PV mới
```
sudo vgextend vgdata /dev/sdc
sudo vgs
```

Mở rộng LV thêm 15GiB
```
sudo lvextend -L +30G /dev/vgdata/lvdata
sudo lvs
```

Mở rộng filesystem online (xfs):
```
df -h /data
sudo xfs_growfs /data
df -h /data
```

# Lab 3: Mở rộng rồi, thì h ta thu nhỏ dung lượng lại 
Mục tiêu: Giảm /data từ 25 GiB xuống 18 GiB.

> Lưu ý: **XFS không hỗ trợ thu nhỏ (shrink)** trực tiếp như ext4. Để giảm dung lượng LV dùng XFS, cần backup dữ liệu → giảm LV → format lại XFS → restore dữ liệu.

Bước làm

Kiểm tra còn dùng dung lượng < 18 GiB
```
df -h /data
```

Backup dữ liệu và umount
```
sudo tar czf /root/data-shrink-backup.tgz -C /data .
sudo umount /data
```

Thu nhỏ LV, format lại XFS và restore
```
sudo lvreduce --fs ignore -L 18G /dev/vgdata/lvdata
sudo mkfs.xfs -f /dev/vgdata/lvdata
sudo mount /dev/vgdata/lvdata /data
sudo tar xzf /root/data-shrink-backup.tgz -C /data
df -h /data
```

(Nếu cập nhật `/etc/fstab` bằng UUID, nhớ cập nhật lại UUID mới của `/dev/vgdata/lvdata` sau khi `mkfs.xfs -f`.)

Nguyên tắc: với ext4 là FS → LV (thu nhỏ); LV → FS (mở rộng). Với XFS chỉ mở rộng online được (`xfs_growfs`), không thu nhỏ trực tiếp.


# Lab 4: Snapshot LVM cho hot backup.
“Snapshot LVM cho backup nóng” nghĩa là bạn chụp nhanh (snapshot) một Logical Volume (LV) đang sử dụng mà không dừng dịch vụ (không unmount, không downtime), rồi dùng “bản ảnh” đó để sao lưu.
Sau này khi mn làm việc với EBS trên cloud, mọi người sẽ không thấy bỡ ngỡ nữa.
- LVM snapshot dùng cơ chế Copy-on-Write (COW):
- Ngay khi tạo snapshot, snapshot = ảnh chụp logic tại thời điểm T0 nhưng rất nhẹ (chưa copy dữ liệu).
- Từ sau T0, mỗi lần dữ liệu gốc thay đổi, LVM sao chép khối cũ sang vùng snapshot trước khi ghi mới vào LV gốc. Nhờ vậy snapshot giữ nguyên “bức ảnh” T0 cho bạn backup.
- “Backup nóng” = backup online: ứng dụng/OS vẫn chạy, volume vẫn mount/ghi bình thường trong lúc bạn sao lưu từ snapshot.

Mục tiêu: Tạo snapshot 5GiB, mount read-only để sao lưu.

Bước làm

1) Tạo snapshot
```
sudo lvcreate -L 5G -s -n lvdata_snap /dev/vgdata/lvdata
```
-> /dev/vgdata/lvdata_snap là “ảnh chụp” thời điểm hiện tại.

2) Mount snapshot để backup
```
sudo mkdir -p /mnt/snap
sudo mount -o ro,nouuid /dev/vgdata/lvdata_snap /mnt/snap
sudo tar czf /root/data-backup.tgz -C /mnt/snap .
```

3) Tháo & xóa snapshot
```
sudo umount /mnt/snap
sudo lvremove -y /dev/vgdata/lvdata_snap
```

Ứng dụng thực tế
Backup dữ liệu nhất quán cho DB/file server mà không khóa ghi lâu.

# Lab 5 : Di dời khỏi đĩa sắp hỏng: pvmove → vgreduce
Mục tiêu: Dịch dữ liệu từ PV /dev/sdb sang /dev/sdc mà không downtime.
Bước làm:

- Xem mapping extents
```
sudo pvs -o+pv_used
sudo lvs -o+devices
```

- Di chuyển dữ liệu ra khỏi /dev/sdb
```
sudo pvmove /dev/sdb /dev/sdc
```

Ý nghĩa: Copy các extents của LV từ PV cũ sang PV mới.

- Loại hẳn PV cũ khỏi VG
```
sudo vgreduce vgdata /dev/sdb
sudo pvremove /dev/sdb
sudo vgs; sudo pvs
```

# Lab 6 : Thin Provisioning + kiểm soát over-provision
Mục tiêu: Dùng thin pool để cấp nhiều LV “ảo” hơn dung lượng thực, theo dõi và xử lý khi đầy.
- Thin Provisioning (cấp phát mỏng) là cách chúng ta “hứa cho dùng nhiều”, nhưng chỉ tiêu tốn dung lượng thật khi dữ liệu thật sự được ghi.
- Over-provision là việc cấp (virtual size) nhiều hơn dung lượng vật lý đang có trong pool — chấp nhận “bán vé quá chỗ” có kiểm soát.
- Với LVM thường (thick): tạo LV 200 GB là trừ ngay 200 GB trong VG, dù bên trong mới dùng 5 GB.
Với LVM thin:
- Ta tạo thin-pool (ví dụ 100 GB thực).
- Tạo thin LV (virtual) 2 máy, mỗi cái 200 GB (tổng 400 GB) → over-provision so với 100 GB thực.
- Khi hệ thống thực sự ghi dữ liệu, pool mới tiêu hao dung lượng (theo block đã ghi).
- Lợi ích: triển khai nhanh, tận dụng tốt không gian (nhiều LV “ảo” cho team/app/dev/test).
- Rủi ro: nếu mọi người ghi dữ liệu nhiều cùng lúc, pool đầy → I/O lỗi/treo nếu không giám sát & tự mở rộng.

# Bước làm

- Tạo thin pool 50 GiB
```
sudo lvcreate -L 50G -T vgdata/poolthin
sudo lvs -a
```

- Tạo 2 thin LV (mỗi cái 80 GiB, over-provision)
```
sudo lvcreate -V 80G -T vgdata/poolthin -n lvapp1
sudo lvcreate -V 80G -T vgdata/poolthin -n lvapp2
sudo mkfs.xfs /dev/vgdata/lvapp1
sudo mkfs.xfs /dev/vgdata/lvapp2
sudo mkdir /app1 /app2
sudo mount /dev/vgdata/lvapp1 /app1
sudo mount /dev/vgdata/lvapp2 /app2
df -h /app1 /app2
```

- Theo dõi Pool usage
```
sudo lvs -a -o+seg_monitor,segtype,data_percent,metadata_percent,lv_time
```

- Khi data_percent tiệm cận 100% → mở rộng pool
```
sudo lvextend -L +20G vgdata/poolthin
```
- ext4/xfs bên trong thin LV không cần thao tác gì nếu không thay đổi LV size
