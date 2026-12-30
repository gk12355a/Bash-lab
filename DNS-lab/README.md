# Lab DNS & DHCP Nội Bộ (`labdns.arch`)

Hướng dẫn nhanh cho bộ script tại `/home/dtkien5/Bash-lab/DNS-lab`. Tài liệu kiến trúc chi tiết và **toàn bộ mã nguồn script/config** nằm trong [LAB-GUIDE.md](./LAB-GUIDE.md).

## Mô hình 3 VM (`VMnet8` — `192.168.23.0/24`)

| Máy | IP | Vai trò |
| --- | --- | --- |
| **Máy host VMware** | Gateway `192.168.23.2` | Tắt DHCP mặc định trên `VMnet8` |
| **VM1** | `192.168.23.130` (tĩnh) | BIND9 (`named`), ISC DHCP Server (`isc-dhcp-server`), Webmin (`:10000`) |
| **VM2** | `192.168.23.129` (DHCP reservation theo MAC `00:0c:29:5b:2a:19`) | Nginx Web Server (`labdns.arch`) |
| **VM3** | DHCP động (pool `.150–.200`, ban đầu `.128`) | Client thuần — không sửa `/etc/hosts` hay `/etc/resolv.conf` |

## Thứ tự chạy nhanh

1. **Trên Máy host VMware:** *Virtual Network Editor* → `VMnet8` → bỏ tích *"Use local DHCP service to distribute IP address to VMs"*.
2. **Trên VM1 (`192.168.23.130`):**
   ```bash
   cd /home/dtkien5/Bash-lab/DNS-lab
   sudo bash install.sh
   sudo bash setup-dhcp.sh
   sudo bash setup-webmin.sh
   ```
3. **Trên VM2 (`192.168.23.129`):**
   ```bash
   sudo apt update && sudo apt install -y nginx && sudo systemctl enable --now nginx
   sudo dhclient -r ens33 && sudo dhclient ens33
   ```
4. **Trên VM3 (Client):**
   ```bash
   sudo dhclient -r ens33 && sudo dhclient ens33   # hoặc reboot VM
   curl http://labdns.arch
   ```

## Danh sách script (tất cả chạy trên **VM1 `192.168.23.130`**)

| Script | Công dụng |
| --- | --- |
| `install.sh` | Cài BIND9 + UFW, tắt `DNSStubListener`, trỏ `/etc/resolv.conf` → `127.0.0.1` |
| `setup-dhcp.sh` | Cài `isc-dhcp-server`, phát Option 6 (`192.168.23.130`) & Option 15 (`labdns.arch`), cập nhật zone trỏ `.129` |
| `setup-webmin.sh` | Cài Webmin từ repo chính thức, mở UFW `10000/tcp` cho LAN (`https://192.168.23.130:10000`) |
| `fix-labdns-zone.sh` | Sửa lỗi lệch `SOA`/`NS`/`CNAME` trong `db.labdns.arch` (thêm `--remove-labdns2` để xóa luôn `labdns2.arch`) |
| `cleanup.sh` | Rollback an toàn dịch vụ/UFW/`systemd-resolved` (thêm `--purge-packages` để gỡ hẳn gói & dữ liệu) |
| `dns-lab.sh` | File có sẵn từ trước trong thư mục (giữ nguyên) |
