# Thiết lập BIND9 DNS Server cho mạng LAN (`labdns.arch`)

Thư mục này chứa bộ file cấu hình và script cài đặt tự động dựa trên thông số đã thống nhất:

| Hạng mục | Cấu hình |
| --- | --- |
| OS / Server | Ubuntu 24.04.4 LTS (`192.168.23.130/24`) |
| Phần mềm | BIND9 (`named`), chế độ chỉ IPv4 (`-4`) |
| Listen / ACL | `127.0.0.1`, `192.168.23.130` — chỉ cho phép `127.0.0.0/8` & `192.168.23.0/24` |
| Forward Zone | `labdns.arch` (`/etc/bind/zones/db.labdns.arch`) |
| Reverse Zone | `23.168.192.in-addr.arpa` (`/etc/bind/zones/db.192.168.23`) |
| Bản ghi ban đầu | `ns1.labdns.arch` ↔ `192.168.23.130` (kèm mẫu comment) |
| External DNS | Forward only tới `1.1.1.1`, `8.8.8.8` + `dnssec-validation auto` |
| `systemd-resolved` | Tắt `DNSStubListener` qua drop-in, trỏ `/etc/resolv.conf` về `127.0.0.1` |
| Firewall (UFW) | Mở `22/tcp` (SSH) + `53/tcp`, `53/udp` chỉ từ `192.168.23.0/24` |
| Logging | Ghi query log vào `/var/log/named/query.log` (tự xoay vòng: 5 file × 10 MB) |

## Cách chạy cài đặt

```bash
cd /home/dtkien5/Bash-lab/DNS-lab
sudo bash install.sh
```

Script tự động:
1. Cài `bind9`, `bind9utils`, `dnsutils`, `ufw`.
2. Sao lưu cấu hình cũ vào `/var/backups/bind9-setup-<timestamp>/`.
3. Chép file cấu hình, tạo `/var/log/named/` đúng quyền AppArmor (`bind:bind`).
4. Kiểm tra cú pháp bằng `named-checkconf` và `named-checkzone`.
5. Tắt `DNSStubListener` của `systemd-resolved`, bật `named`, cập nhật `/etc/resolv.conf`.
6. Cấu hình và bật UFW (mở SSH trước).
7. Chạy `dig` kiểm tra phân giải xuôi, ngược và forward ra Internet.

## Cách thêm bản ghi mới sau này

1. Sửa `/etc/bind/zones/db.labdns.arch` (thêm bản ghi `A`/`CNAME`/...) và **tăng giá trị Serial** (ví dụ `2026123001` → `2026123002`).
2. Nếu cần PTR, sửa tương tự trong `/etc/bind/zones/db.192.168.23` và **tăng Serial**.
3. Kiểm tra và reload:
   ```bash
   sudo named-checkconf
   sudo named-checkzone labdns.arch /etc/bind/zones/db.labdns.arch
   sudo named-checkzone 23.168.192.in-addr.arpa /etc/bind/zones/db.192.168.23
   sudo rndc reload
   ```

## Kiểm tra query log

```bash
sudo tail -f /var/log/named/query.log
```

## Rollback (nếu cần khôi phục)

```bash
# Thay <BACKUP_DIR> bằng đường dẫn in ra khi chạy install.sh
sudo systemctl disable --now named
sudo rm -f /etc/systemd/resolved.conf.d/99-disable-stub.conf
sudo systemctl restart systemd-resolved
sudo ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf
```

## Lưu ý về netplan

Khi kiểm tra hệ thống, `resolvectl status` hiển thị `DNS Domain: 8.8.4.4` trên interface `ens33` (nhiều khả năng do gõ nhầm DNS phụ vào mục search domain trong `/etc/netplan/50-cloud-init.yaml`). Bạn nên kiểm tra lại bằng `sudo cat /etc/netplan/50-cloud-init.yaml` và chỉnh lại nếu cần thiết.
