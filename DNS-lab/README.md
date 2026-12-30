# Lab DNS & DHCP Nội Bộ (BIND9 + DHCP + Webmin)

Hướng dẫn nhanh cho bộ script tại `/home/dtkien5/Bash-lab/DNS-lab`. Tài liệu kiến trúc chi tiết và **toàn bộ mã nguồn script/config** nằm trong [LAB-GUIDE.md](./LAB-GUIDE.md).

> **Thiết kế mới:** `install.sh` chỉ cài **BIND9 cơ bản** (resolver/forwarder + ACL + query log + UFW), `setup-dhcp.sh` chỉ cài **DHCP Server** — **không tự tạo zone/domain nào**. Sau khi cài `setup-webmin.sh`, bạn tự thêm domain trực tiếp trên Webmin (**Servers → BIND DNS Server**).

## Mô hình 3 VM (`VMnet8` — `192.168.23.0/24`)

| Máy | IP | Vai trò |
| --- | --- | --- |
| **Máy host VMware** | Gateway `192.168.23.2` | Tắt DHCP mặc định trên `VMnet8` |
| **VM1** | `192.168.23.130` (tĩnh) | BIND9 (`named`), ISC DHCP Server (`isc-dhcp-server`), Webmin (`:10000`) |
| **VM2** | `192.168.23.129` (DHCP reservation theo MAC `00:0c:29:5b:2a:19`) | Nginx Web Server |
| **VM3** | DHCP động (pool `.150–.200`) | Client thuần — không sửa `/etc/hosts` hay `/etc/resolv.conf` |

## Thứ tự chạy

1. **Trên Máy host VMware:** *Virtual Network Editor* → `VMnet8` → bỏ tích *"Use local DHCP service to distribute IP address to VMs"*.
2. **Trên VM1 (`192.168.23.130`):**
   ```bash
   cd /home/dtkien5/Bash-lab/DNS-lab
   sudo bash install.sh        # Chỉ cài BIND9 cơ bản (chưa tạo domain/zone)
   sudo bash setup-dhcp.sh     # Chỉ cài DHCP Server (Option 6 -> .130, ghim .129)
   sudo bash setup-webmin.sh   # Cài Webmin (https://192.168.23.130:10000)
   ```
3. **Trên trình duyệt (máy LAN/Host):** mở `https://192.168.23.130:10000` → **Servers → BIND DNS Server → Create master zone** để tự thêm domain bạn muốn.
4. **Trên VM2 (`192.168.23.129`) & VM3 (Client):**
   ```bash
   sudo dhclient -r ens33 && sudo dhclient ens33   # hoặc reboot VM
   ```

## Danh sách script (tất cả chạy trên **VM1 `192.168.23.130`**)

| Script | Công dụng |
| --- | --- |
| `install.sh` | Cài BIND9 cơ bản + UFW (`22`, `53`), tắt `DNSStubListener`, trỏ `/etc/resolv.conf` → `127.0.0.1` (**không tạo zone**) |
| `setup-dhcp.sh` | Cài `isc-dhcp-server`, phát Option 6 (`192.168.23.130`), ghim `.129` cho Nginx (**không đụng zone BIND9**) |
| `setup-webmin.sh` | Cài Webmin từ repo chính thức, mở UFW `10000/tcp` cho LAN |
| `fix-labdns-zone.sh` | Script dọn dẹp lỗi cũ (chỉ dùng nếu có zone `labdns.arch` mẫu bị lệch) |
| `cleanup.sh` | Rollback an toàn dịch vụ/UFW/`systemd-resolved` (thêm `--purge-packages` để gỡ hẳn gói & dữ liệu) |
| `dns-lab.sh` | File có sẵn từ trước trong thư mục (giữ nguyên) |
