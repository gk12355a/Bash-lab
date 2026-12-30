# Tài liệu Bài Lab: Hệ thống DNS & DHCP Nội Bộ (Mô phỏng mạng công ty)

Tài liệu này tổng hợp toàn bộ kiến trúc, thành phần, cấu hình thực tế, quy trình vận hành và **toàn bộ mã nguồn bash script + file cấu hình** của bài lab **3 máy ảo (VMware NAT `VMnet8`)** — tái hiện đúng cơ chế *"kết nối mạng là truy cập được tên miền nội bộ, không cần sửa `/etc/hosts` hay `/etc/resolv.conf` trên client"*.

> [!NOTE]
> Tài liệu được viết theo dạng **độc lập 100%**: tất cả 5 bash script và 6 file cấu hình đều được nhúng đầy đủ ngay trong mục 8 và mục 9 để bạn có thể copy-paste dựng lại hoặc dọn dẹp bài lab ở bất kỳ đâu.

---

## 1. Mục tiêu bài lab

- Xây dựng **DNS Server nội bộ (BIND9)** quản lý các zone riêng (`labdns.arch`, `labdns2.arch`), reverse zone (`23.168.192.in-addr.arpa`) và forward truy vấn Internet ra `1.1.1.1` / `8.8.8.8`.
- Xây dựng **DHCP Server (`isc-dhcp-server`)** tự động cấp IP, Gateway, **Option 6 (DNS Server)** và **Option 15 (Search Domain)** cho mọi máy trong LAN — thay thế DHCP mặc định của VMware.
- Ghim cố định IP (**DHCP Static Reservation**) theo địa chỉ MAC cho server dịch vụ (Nginx `.129`) để tránh lệch bản ghi DNS.
- Triển khai **Webmin** để quản lý zone/bản ghi DNS và DHCP trực quan qua giao diện web.
- Kiểm chứng trên máy client thuần (`.128`): không cấu hình host/resolver thủ công vẫn truy cập được `http://labdns.arch` và `http://labdns2.arch`.

---

## 2. Mô hình kiến trúc & Luồng hoạt động

### 2.1. Sơ đồ tổng thể (`192.168.23.0/24` — VMware `VMnet8`)

```mermaid
flowchart LR
    GW["VMware NAT Gateway\n(192.168.23.2)\n(Đã tắt DHCP mặc định)"]
    EXT["Upstream DNS\n(1.1.1.1 / 8.8.8.8)"]
    ADM["Admin Browser\n(Mạng LAN 192.168.23.0/24)"]

    subgraph VM1["VM1: DNS + DHCP + Webmin (192.168.23.130)"]
        BIND["BIND9 (named)\nUDP/TCP 53"]
        DHCP["ISC DHCP Server\nUDP 67 (ens33)"]
        WEB["Webmin UI\nHTTPS 10000"]
    end

    subgraph VM2["VM2: Web Server (192.168.23.129)"]
        NGINX["Nginx\nTCP 80\n(MAC: 00:0c:29:5b:2a:19)"]
    end

    subgraph VM3["VM3: Client thuần (DHCP động / .128)"]
        CLI["curl / Browser\n(systemd-resolved)"]
    end

    CLI -- "1. DHCP Discover/Ack\n(Option 6 & 15)" --> DHCP
    CLI -- "2. DNS Query\n(labdns.arch / labdns2.arch)" --> BIND
    CLI -- "3. HTTP GET\nHost: labdns.arch" --> NGINX
    NGINX -. "DHCP Reservation (.129)" .-> DHCP
    BIND -- "Forward Internet DNS" --> EXT
    EXT -. "qua Gateway" .- GW
    ADM -- "Quản trị DNS & DHCP" --> WEB
```

### 2.2. Luồng xử lý 3 giai đoạn khi client truy cập `http://labdns.arch`

```mermaid
sequenceDiagram
    participant C as VM3 Client (không cấu hình tay)
    participant D as VM1 DHCP + BIND9 (192.168.23.130)
    participant W as VM2 Nginx (192.168.23.129)
    participant U as Upstream DNS (1.1.1.1 / 8.8.8.8)

    Note over C,D: Giai đoạn 1: Tự động nhận cấu hình mạng (DHCP)
    C->>D: DHCP Discover (broadcast UDP 67)
    D-->>C: DHCP Offer / Ack (IP, GW .2, DNS .130, Domain labdns.arch)

    Note over C,D: Giai đoạn 2: Phân giải tên miền (DNS)
    C->>D: Query A labdns.arch? (UDP/53)
    D-->>C: Answer: 192.168.23.129 (từ zone nội bộ)
    opt Truy vấn tên miền Internet (vd: google.com)
        C->>D: Query A google.com?
        D->>U: Forward query
        U-->>D: Public IP
        D-->>C: Trả kết quả & lưu cache
    end

    Note over C,W: Giai đoạn 3: Kết nối Web (HTTP)
    C->>W: HTTP GET / Host: labdns.arch (TCP/80)
    W-->>C: 200 OK - "Welcome to nginx!"
```

---

## 3. Bảng thành phần bài lab

| Thành phần | IP / Dải IP | MAC / Interface | Dịch vụ chính | Cổng sử dụng | Vai trò |
| --- | --- | --- | --- | --- | --- |
| **VMware `VMnet8` Gateway** | `192.168.23.2/24` | — | NAT Gateway *(đã tắt DHCP)* | — | Định tuyến ra Internet cho cả 3 VM |
| **VM1 — Server hạ tầng** | `192.168.23.130/24` *(tĩnh)* | `ens33` (Ubuntu 24.04.4 LTS, 1 vCPU, 1.9 GiB RAM) | `named` (BIND9), `isc-dhcp-server`, `webmin` | `53/tcp,udp`, `67/udp`, `10000/tcp`, `22/tcp` | DNS nội bộ + forwarder, DHCP Server, giao diện quản trị Webmin |
| **VM2 — Web Server** | `192.168.23.129/24` *(DHCP Reservation)* | `00:0c:29:5b:2a:19` (`ens33`, `dhcp4: true`) | `nginx` *(có sẵn `docker0`)* | `80/tcp` | Phục vụ web `labdns.arch` / `labdns2.arch` (hoặc làm Reverse Proxy/LB) |
| **VM3 — Client thuần** | `.128` ban đầu / pool `.150–.200` | `ens33` (`dhcp4: true`) | `systemd-resolved`, `curl`/browser | — | Giả lập thiết bị người dùng mới vào mạng (zero config) |

---

## 4. Thông số cấu hình & Trạng thái thực tế đã xác minh trên `.130`

### 4.1. Trạng thái dịch vụ & cổng lắng nghe trên VM1 (`.130`)

> [!IMPORTANT]
> **Trạng thái hiện tại (sau khi chạy `cleanup.sh` để sẵn sàng dựng lại từ đầu):**
> `named`, `isc-dhcp-server` và `webmin` đều đang `inactive` (đã dừng & tắt khởi động cùng hệ thống). `systemd-resolved` đã quay lại chiếm `127.0.0.53:53` / `127.0.0.54:53`, `/etc/resolv.conf` là symlink về `/run/systemd/resolve/stub-resolv.conf`, và UFW chỉ mở `22/tcp` (SSH). Các gói đã cài và backup `/var/backups/bind9-setup-20261230-025235` vẫn còn sẵn.

| Dịch vụ | Hiện tại (sau cleanup) | Khi lab đang chạy |
| --- | --- | --- |
| `named` (BIND9) | `inactive` | `active` — lắng nghe `127.0.0.1:53` & `192.168.23.130:53` (`tcp`/`udp`), chế độ IPv4 (`-4`) |
| `isc-dhcp-server` | `inactive` | `active` — lắng nghe `0.0.0.0:67/udp` trên interface `ens33` |
| `webmin` | `inactive` | `active` — lắng nghe `*:10000` (`https://192.168.23.130:10000`) |
| `systemd-resolved` | `active` (stub `127.0.0.53/54`) | `active` với `DNSStubListener=no`; `/etc/resolv.conf` trỏ về `127.0.0.1` (`search labdns.arch`) |

### 4.2. Chi tiết BIND9 (`/etc/bind/`)

- **ACL & Bảo mật:** chỉ cho phép `127.0.0.0/8` và `192.168.23.0/24` (`lan_clients`); `allow-transfer { none; }`; `version "not disclosed";`; `forward only;` tới `1.1.1.1`, `8.8.8.8`; `dnssec-validation auto;`.
- **Logging:** `querylog yes;` ghi vào `/var/log/named/query.log` (5 file × 10 MB) và `/var/log/named/named.log` (3 file × 10 MB), thư mục sở hữu `bind:bind` (tương thích AppArmor trên Ubuntu 24.04).
- **Zones đang khai báo trong `/etc/bind/named.conf.local`:**

| Zone | File cấu hình thực tế | Bản ghi đang hoạt động | Kết quả `dig @127.0.0.1` |
| --- | --- | --- | --- |
| `labdns.arch` | `/etc/bind/zones/db.labdns.arch` | `ns1` → `.130`, `@` → `.129` *(xem cảnh báo dọn dẹp bên dưới)* | `labdns.arch` → `192.168.23.129`<br>`ns1.labdns.arch` → `192.168.23.130` |
| `labdns2.arch` | `/var/lib/bind/labdns2.arch.hosts` *(tạo qua Webmin)* | `ns1` → `.130`, `@` → `.129`, `www` → `CNAME labdns2.arch.` | `labdns2.arch` → `192.168.23.129` |
| `23.168.192.in-addr.arpa` | `/etc/bind/zones/db.192.168.23` | `130` → `ns1.labdns.arch.`, `129` → `labdns.arch.` | PTR `.130` → `ns1.labdns.arch.`<br>PTR `.129` → `labdns.arch.` |

> [!WARNING]
> **Điểm lệch nhỏ trên file thực tế `/etc/bind/zones/db.labdns.arch`:**
> Do lần chỉnh sửa thử trong Webmin trước đó, file `/etc/bind/zones/db.labdns.arch` hiện vẫn để `SOA`, `NS` là `ns1.labdns2.arch.` và `www IN CNAME labdns2.arch.`. Hãy chạy script `fix-labdns-zone.sh` (xem mục 8.4) để dọn sạch về `labdns.arch.` (hoặc thêm cờ `--remove-labdns2` nếu muốn gỡ luôn `labdns2.arch`).
>
> Ngoài ra, trước đó `ens33` có dòng `DNS Domain: 8.8.4.4` (nhiều khả năng nằm trong `/etc/netplan/50-cloud-init.yaml`, chỉ root đọc được); nên kiểm tra lại khi có dịp.

### 4.3. Chi tiết DHCP Server (`/etc/dhcp/dhcpd.conf`)

- `authoritative;` trên subnet `192.168.23.0/24` (interface `ens33`)
- Pool cấp động: **`192.168.23.150` – `192.168.23.200`** (chừa `.128`, `.129`, `.130`)
- Lease time: mặc định `3600s` (1 giờ), tối đa `86400s` (24 giờ)
- `option routers`: `192.168.23.2`
- `option domain-name-servers` **(Option 6)**: `192.168.23.130`
- `option domain-name` **(Option 15)**: `"labdns.arch"`
- Static reservation cho Nginx VM2: MAC `00:0c:29:5b:2a:19` → `192.168.23.129`

### 4.4. Quy tắc Firewall (UFW) trên `.130`

| Rule | Mục đích |
| --- | --- |
| `allow 22/tcp` | Quản trị SSH |
| `allow from 192.168.23.0/24 to any port 53 proto tcp/udp` | Truy vấn DNS từ LAN |
| `allow in on ens33 from any port 68 to any port 67 proto udp` | Nhận DHCP Discover/Request |
| `allow from 192.168.23.0/24 to any port 10000 proto tcp` | Truy cập Webmin từ LAN |

*(Bản sao lưu cấu hình gốc trước khi cài đặt nằm tại `/var/backups/bind9-setup-20261230-025235`.)*

---

## 5. Cấu trúc thư mục & Quy trình triển khai từ đầu

```text
DNS-lab/
├── install.sh                 # Cài BIND9 + UFW + tắt DNSStubListener
├── setup-dhcp.sh              # Cài isc-dhcp-server + cập nhật zone trỏ .129
├── setup-webmin.sh            # Cài Webmin + mở UFW 10000/tcp
├── fix-labdns-zone.sh         # Sửa lỗi lệch SOA/NS/CNAME trong db.labdns.arch
├── cleanup.sh                 # Rollback/dọn dẹp toàn bộ bài lab
├── dns-lab.sh                 # File có sẵn từ trước trong thư mục (giữ nguyên)
├── LAB-GUIDE.md               # Bản sao của tài liệu đầy đủ này
├── README.md                  # Hướng dẫn nhanh & bảng tóm tắt
└── configs/
    ├── 99-disable-stub.conf
    ├── db.192.168.23
    ├── db.labdns.arch
    ├── dhcpd.conf
    ├── named.conf.local
    └── named.conf.options
```

**Thứ tự dựng lại bài lab (ghi rõ nơi chạy từng bước):**

| Bước | Chạy trên máy nào | Hành động / Lệnh |
| --- | --- | --- |
| **1** | **Máy host VMware** (Windows/Linux/macOS) | Mở *Virtual Network Editor* → chọn `VMnet8` → bỏ tích *"Use local DHCP service to distribute IP address to VMs"* → Apply/OK |
| **2** | **VM1 (`192.168.23.130`)** — DNS + DHCP + Webmin | Cài BIND9, DHCP Server và Webmin (xem 3 lệnh bên dưới) |
| **3** | **VM2 (`192.168.23.129`)** — Nginx Web Server | Đảm bảo `dhcp4: true`, cài và bật Nginx (xem lệnh bên dưới) |
| **4** | **VM3 (Client động / `.128`)** | Đảm bảo `dhcp4: true`, xin lại DHCP và truy cập `http://labdns.arch` |

```bash
# [Chạy trên VM1 — 192.168.23.130]
sudo bash /home/dtkien5/Bash-lab/DNS-lab/install.sh
sudo bash /home/dtkien5/Bash-lab/DNS-lab/setup-dhcp.sh
sudo bash /home/dtkien5/Bash-lab/DNS-lab/setup-webmin.sh
```

```bash
# [Chạy trên VM2 — 192.168.23.129]
sudo apt update && sudo apt install -y nginx
sudo systemctl enable --now nginx
```

```bash
# [Chạy trên VM3 — Client động / .128]
sudo dhclient -r ens33 && sudo dhclient ens33    # hoặc reboot VM / sudo networkctl renew ens33
curl http://labdns.arch
```

> [!TIP]
> **Làm sao để các VM tự nhận `.130` làm DHCP server?**
> Client không cấu hình trỏ tay về `.130` — nó gửi broadcast `DHCP Discover` ra mạng `VMnet8`. Chỉ cần: (1) tất cả VM nối cùng **`VMnet8` (NAT)**, (2) đã **tắt DHCP mặc định của VMware** trên `VMnet8`, (3) `isc-dhcp-server` đang chạy trên **VM1 (`.130`)**, và (4) renew lại DHCP trên **VM2/VM3** (xác minh trên VM1 bằng `sudo journalctl -u isc-dhcp-server -n 20 --no-pager` hoặc `sudo cat /var/lib/dhcp/dhcpd.leases`).

**Bảng tra cứu nhanh: script/cấu hình nào chạy hoặc nằm ở đâu?**

| Thành phần | Chạy / đặt trên máy | Lưu ý |
| --- | --- | --- |
| `install.sh`, `setup-dhcp.sh`, `setup-webmin.sh` | **VM1 (`192.168.23.130`)** | Cần quyền `sudo` |
| `fix-labdns-zone.sh`, `cleanup.sh` | **VM1 (`192.168.23.130`)** | Cần quyền `sudo` |
| `configs/*` (6 file config) | **VM1 (`192.168.23.130`)** | Tự động copy vào `/etc/bind`, `/etc/dhcp`, `/etc/systemd/resolved.conf.d` |
| Trình duyệt quản trị Webmin | **Máy bất kỳ trong LAN** (`192.168.23.0/24`) hoặc **Host** | Truy cập `https://192.168.23.130:10000` |
| Nginx (cổng `80/tcp`) | **VM2 (`192.168.23.129`)** | Nhận cố định IP `.129` từ DHCP trên VM1 |
| `curl` / `dig` kiểm thử người dùng cuối | **VM3 (Client động / `.128`)** | Không sửa `/etc/hosts` hay `/etc/resolv.conf` |

---

## 6. Vận hành & Quản trị thường gặp

### 6.1. Thêm domain mới (vd: `coroot.arch`) hoặc subdomain qua Webmin
- **Truy cập Webmin:** `https://192.168.23.130:10000` → đăng nhập user Linux có quyền `sudo` (vd: `dtkien5`).
- **Thêm subdomain** (vd: `api.labdns.arch`):
  **Servers → BIND DNS Server →** chọn zone `labdns.arch` → **IPv4 Address** → *Name:* `api`, *Address:* `192.168.23.129` → **Create** → bấm icon **Apply Configuration** (`↻`) góc trên bên phải.
- **Tạo domain hoàn toàn mới** (vd: `coroot.arch`):
  **Servers → BIND DNS Server → Create master zone** → điền `coroot.arch`, master server `ns1.coroot.arch`, email `admin@coroot.arch` → thêm `IPv4 Address` cho `ns1` (`.130`) và tên trống `@` (IP server đích) → bấm **Apply Configuration** (`↻`).
- **Đổi tên một domain** (không sửa trực tiếp tên zone cũ): tạo zone mới → thêm bản ghi → **Return to zone list** → mở zone cũ → **Delete Zone** → **Apply Configuration** (`↻`). *(Nếu muốn đổi cả search domain phát xuống client thì sửa thêm `option domain-name` trong **Servers → DHCP Server**.)*

> [!TIP]
> Không cần sửa bất kỳ cấu hình nào trên DHCP hay máy client khi thêm domain mới — mọi client đã dùng DNS `192.168.23.130` sẽ tự phân giải được ngay sau khi Apply.

### 6.2. Kết hợp với Nginx Reverse Proxy / Load Balancer
Khi có nhiều backend service, **mọi domain web** (`labdns.arch`, `coroot.arch`, `api.labdns.arch`…) đều trỏ bản ghi `A` về **duy nhất IP của Nginx LB (`.129`)**. Nginx dựa vào HTTP header `Host` (`server_name`) để định tuyến (`proxy_pass`) tới từng `upstream` backend:
- Thêm/bớt backend không phải sửa DNS và không dính TTL cache.
- Dễ tập trung chứng chỉ SSL/TLS tại một điểm duy nhất.

### 6.3. So sánh cấu hình IP trên máy client (`.128`)

| Phương án | Hành vi với DNS nội bộ | Khi nào dùng |
| --- | --- | --- |
| **DHCP động** (`dhcp4: true`) | Tự nhận DNS `.130` & `search labdns.arch` qua Option 6 & 15 | Máy người dùng / client kiểm thử |
| **DHCP Static Reservation** (`dhcp4: true` + ghim MAC trên `.130`) | Giữ IP cố định **và** vẫn tự nhận DNS/domain từ DHCP | Máy server nội bộ (như Nginx `.129`) |
| **IP tĩnh thủ công** (`dhcp4: false` trong Netplan) | **Không** nhận DHCP — bắt buộc tự khai báo `nameservers: { addresses: [192.168.23.130], search: [labdns.arch] }` | Server hạ tầng lõi (như DNS/DHCP `.130`) |

*(Lưu ý: IP tĩnh thủ công phải nằm ngoài dải pool động `.150–.200` để tránh trùng IP.)*

---

## 7. Kiểm tra, Debug & Nghiệm thu

```bash
# ==========================================================
# [Chạy trên VM1 — 192.168.23.130] Theo dõi & kiểm tra cú pháp
# ==========================================================
sudo tail -f /var/log/named/query.log

sudo named-checkconf
sudo named-checkzone labdns.arch /etc/bind/zones/db.labdns.arch
sudo named-checkzone 23.168.192.in-addr.arpa /etc/bind/zones/db.192.168.23
sudo dhcpd -t -cf /etc/dhcp/dhcpd.conf
```

```bash
# ==========================================================
# [Chạy trên VM2 — 192.168.23.129] Kiểm tra Nginx & IP reservation
# ==========================================================
ip -4 addr show ens33            # kỳ vọng giữ đúng 192.168.23.129/24
sudo systemctl status nginx      # active (running)
curl -I http://127.0.0.1         # HTTP/1.1 200 OK
```

```bash
# ==========================================================
# [Chạy trên VM3 — Client động / .128] Kiểm tra DHCP & DNS
# ==========================================================
resolvectl status                # DNS Servers: 192.168.23.130, DNS Domain: labdns.arch
dig labdns.arch +short           # 192.168.23.129
dig labdns2.arch +short          # 192.168.23.129
dig -x 192.168.23.130 +short     # ns1.labdns.arch.
dig google.com +short            # kiểm tra forward Internet
curl http://labdns.arch          # Welcome to nginx!
```

**Kết quả nghiệm thu đã đạt:**
- `curl http://labdns.arch` trên VM client (không sửa `/etc/hosts` hay `/etc/resolv.conf`) trả về trang `Welcome to nginx!` từ `.129`.
- `/etc/resolv.conf` trên client tự động hiển thị `search labdns.arch` do DHCP `.130` cấp xuống.
- BIND9 phân giải chính xác `labdns.arch`, `labdns2.arch`, PTR ngược (`.129`, `.130`) và forward thành công domain Internet (`google.com` → `142.250.198.206`).
- Webmin hoạt động trên `https://192.168.23.130:10000` và đã tạo thành công zone `labdns2.arch`.

---

## 8. Toàn bộ mã nguồn các Bash Script

> [!IMPORTANT]
> **Tất cả 5 script bên dưới đều chạy trên VM1 (`192.168.23.130`) bằng quyền `sudo`** (không chạy trên VM2 `.129` hay VM3 Client). Riêng bước bật/tắt DHCP mặc định làm trên **Máy host VMware**, và bước renew DHCP làm trên **VM2 & VM3**.

### 8.1. `install.sh` — Cài đặt BIND9, tắt `DNSStubListener` & cấu hình UFW
- **Chạy trên:** **VM1 (`192.168.23.130`)**
- **Lệnh:** `sudo bash install.sh`

```bash
#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${SCRIPT_DIR}/configs"
BACKUP_DIR="/var/backups/bind9-setup-$(date +%Y%m%d-%H%M%S)"
LAN_SUBNET="192.168.23.0/24"
SERVER_IP="192.168.23.130"
DOMAIN="labdns.arch"
REV_ZONE="23.168.192.in-addr.arpa"

if [[ "${EUID}" -ne 0 ]]; then
    echo "Lỗi: Vui lòng chạy script này với quyền sudo:"
    echo "  sudo bash $0"
    exit 1
fi

echo "=== [1/7] Cài đặt BIND9, công cụ kiểm tra DNS và UFW ==="
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y bind9 bind9utils dnsutils ufw

echo "=== [2/7] Sao lưu cấu hình cũ vào ${BACKUP_DIR} ==="
mkdir -p "${BACKUP_DIR}"
cp -a /etc/bind "${BACKUP_DIR}/etc-bind"
cp -a /etc/default/named "${BACKUP_DIR}/default-named" 2>/dev/null || true
if [[ -e /etc/systemd/resolved.conf ]]; then
    cp -a /etc/systemd/resolved.conf "${BACKUP_DIR}/resolved.conf"
fi
if [[ -L /etc/resolv.conf ]]; then
    readlink -f /etc/resolv.conf > "${BACKUP_DIR}/resolv.conf.symlink"
elif [[ -f /etc/resolv.conf ]]; then
    cp -a /etc/resolv.conf "${BACKUP_DIR}/resolv.conf"
fi

echo "=== [3/7] Triển khai cấu hình BIND9 và zone files ==="
mkdir -p /etc/bind/zones
install -o root -g bind -m 644 "${CONFIG_DIR}/named.conf.options" /etc/bind/named.conf.options
install -o root -g bind -m 644 "${CONFIG_DIR}/named.conf.local" /etc/bind/named.conf.local
install -o root -g bind -m 644 "${CONFIG_DIR}/db.labdns.arch" /etc/bind/zones/db.labdns.arch
install -o root -g bind -m 644 "${CONFIG_DIR}/db.192.168.23" /etc/bind/zones/db.192.168.23

# Tạo thư mục log phù hợp quyền AppArmor trên Ubuntu 24.04
mkdir -p /var/log/named
chown bind:bind /var/log/named
chmod 750 /var/log/named

# Chạy BIND9 chỉ với IPv4 để tránh cảnh báo IPv6 không khả dụng
if [[ -f /etc/default/named ]]; then
    if grep -q '^OPTIONS=' /etc/default/named; then
        sed -i 's/^OPTIONS=.*/OPTIONS="-u bind -4"/' /etc/default/named
    else
        echo 'OPTIONS="-u bind -4"' >> /etc/default/named
    fi
fi

echo "=== [4/7] Kiểm tra cú pháp BIND9 và zone files ==="
named-checkconf
named-checkzone "${DOMAIN}" /etc/bind/zones/db.labdns.arch
named-checkzone "${REV_ZONE}" /etc/bind/zones/db.192.168.23

echo "=== [5/7] Tắt DNSStubListener của systemd-resolved và khởi động BIND9 ==="
mkdir -p /etc/systemd/resolved.conf.d
install -o root -g root -m 644 "${CONFIG_DIR}/99-disable-stub.conf" /etc/systemd/resolved.conf.d/99-disable-stub.conf
systemctl restart systemd-resolved

# Thay /etc/resolv.conf sang trỏ trực tiếp về BIND9 cục bộ (127.0.0.1)
# Giữ tạm fallback 1.1.1.1 trong lúc named khởi động? Không cần, named sẽ chạy ngay sau đây.
systemctl enable named
systemctl restart named

rm -f /etc/resolv.conf
cat <<'EOF' > /etc/resolv.conf
nameserver 127.0.0.1
search labdns.arch
options edns0 trust-ad
EOF
chmod 644 /etc/resolv.conf

echo "=== [6/7] Cấu hình Firewall (UFW) ==="
ufw allow 22/tcp comment 'SSH'
ufw allow from "${LAN_SUBNET}" to any port 53 proto tcp comment 'DNS LAN TCP'
ufw allow from "${LAN_SUBNET}" to any port 53 proto udp comment 'DNS LAN UDP'
ufw --force enable
ufw status verbose

echo "=== [7/7] Kiểm tra hoạt động DNS ==="
echo "--- Service status ---"
systemctl --no-pager --lines=5 status named

echo "--- Forward lookup (ns1.${DOMAIN}) ---"
dig @"${SERVER_IP}" "ns1.${DOMAIN}" +short

echo "--- Reverse lookup (${SERVER_IP}) ---"
dig @"${SERVER_IP}" -x "${SERVER_IP}" +short

echo "--- External forwarding (google.com) ---"
dig @"${SERVER_IP}" google.com +short | head -n 3

echo "--- Query log check ---"
ls -la /var/log/named/

cat <<EOF

Hoàn tất!
- Bản sao lưu cấu hình cũ: ${BACKUP_DIR}
- Log truy vấn DNS: /var/log/named/query.log
- Lưu ý nhỏ: Trên server đang có cấu hình 'DNS Domain: 8.8.4.4' trên ens33
  (có thể nằm trong /etc/netplan/50-cloud-init.yaml). Nên kiểm tra lại file đó
  nếu bạn dùng netplan trực tiếp; /etc/resolv.conf hiện đã được trỏ về 127.0.0.1.
EOF
```

### 8.2. `setup-dhcp.sh` — Cài đặt ISC DHCP Server & cập nhật zone BIND9
- **Chạy trên:** **VM1 (`192.168.23.130`)** *(sau khi đã tắt DHCP của `VMnet8` trên **Máy host VMware**)*
- **Lệnh:** `sudo bash setup-dhcp.sh`

```bash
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
```

### 8.3. `setup-webmin.sh` — Cài đặt Webmin & mở cổng `10000/tcp` cho LAN
- **Chạy trên:** **VM1 (`192.168.23.130`)**
- **Lệnh:** `sudo bash setup-webmin.sh` *(sau đó mở trình duyệt trên **máy LAN/Host** truy cập `https://192.168.23.130:10000`)*

```bash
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
```

### 8.4. `fix-labdns-zone.sh` — Dọn dẹp 3 dòng lệch trong `db.labdns.arch` (và tùy chọn xóa `labdns2.arch`)
- **Chạy trên:** **VM1 (`192.168.23.130`)**

Cách dùng (**trên VM1 — `192.168.23.130`**):
- Chỉ sửa lại `db.labdns.arch` (giữ `labdns2.arch`): `sudo bash fix-labdns-zone.sh`
- Sửa `db.labdns.arch` và xóa luôn zone `labdns2.arch`: `sudo bash fix-labdns-zone.sh --remove-labdns2`

```bash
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
```

### 8.5. `cleanup.sh` — Rollback / Dọn dẹp toàn bộ bài lab
- **Chạy trên:** **VM1 (`192.168.23.130`)**

Cách dùng (**trên VM1 — `192.168.23.130`**):
- Rollback an toàn (dừng dịch vụ, khôi phục `systemd-resolved` + `/etc/resolv.conf`, gỡ rule UFW của lab nhưng **giữ nguyên SSH `22/tcp`**, giữ nguyên gói đã cài và backup):
  `sudo bash cleanup.sh`
- Gỡ sạch cả gói `bind9`, `isc-dhcp-server`, `webmin` và dữ liệu zone/log:
  `sudo bash cleanup.sh --purge-packages`

Sau khi chạy xong `cleanup.sh`, nếu muốn quay về mạng NAT mặc định:
- **Trên Máy host VMware:** *Virtual Network Editor* → `VMnet8` → tích lại *"Use local DHCP service to distribute IP address to VMs"*.
- **Trên VM2 (`192.168.23.129`) và VM3 (Client / `.128`):** chạy `sudo dhclient -r ens33 && sudo dhclient ens33` (hoặc reboot VM).

```bash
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
```

---

## 9. Toàn bộ nội dung 6 file cấu hình đi kèm (`configs/`)

> [!NOTE]
> Cả 6 file cấu hình bên dưới đều được đặt và triển khai trên **VM1 (`192.168.23.130`)** (không cần chép sang VM2 hay VM3).

### 9.1. `configs/named.conf.options` → `/etc/bind/named.conf.options` (VM1 `.130`)

```text
acl "lan_clients" {
    127.0.0.0/8;
    192.168.23.0/24;
};

options {
    directory "/var/cache/bind";

    // Lắng nghe trên localhost và IP LAN của server
    listen-on port 53 { 127.0.0.1; 192.168.23.130; };
    listen-on-v6 { none; };

    // Cho phép truy vấn & đệ quy chỉ từ mạng LAN và localhost
    recursion yes;
    allow-query { lan_clients; };
    allow-recursion { lan_clients; };

    // Bảo mật cơ bản
    allow-transfer { none; };
    version "not disclosed";

    // Forward tên miền bên ngoài sang Cloudflare & Google
    forwarders {
        1.1.1.1;
        8.8.8.8;
    };
    forward only;

    // Bật xác thực DNSSEC
    dnssec-validation auto;

    // Bật ghi log truy vấn DNS (chi tiết channel nằm trong block logging bên dưới)
    querylog yes;

    auth-nxdomain no;
};

logging {
    channel query_log {
        file "/var/log/named/query.log" versions 5 size 10m;
        severity info;
        print-time yes;
        print-category yes;
        print-severity yes;
    };

    channel default_log {
        file "/var/log/named/named.log" versions 3 size 10m;
        severity notice;
        print-time yes;
        print-category yes;
        print-severity yes;
    };

    category queries { query_log; };
    category default { default_log; };
    category general { default_log; };
};
```

### 9.2. `configs/named.conf.local` → `/etc/bind/named.conf.local` (VM1 `.130`)

```text
// Forward Zone cho mạng nội bộ labdns.arch
zone "labdns.arch" IN {
    type primary;
    file "/etc/bind/zones/db.labdns.arch";
    allow-update { none; };
};

// Reverse Zone cho dải 192.168.23.0/24
zone "23.168.192.in-addr.arpa" IN {
    type primary;
    file "/etc/bind/zones/db.192.168.23";
    allow-update { none; };
};
```

### 9.3. `configs/db.labdns.arch` → `/etc/bind/zones/db.labdns.arch` (VM1 `.130`)

```dns
$TTL    86400
@       IN      SOA     ns1.labdns.arch. admin.labdns.arch. (
                        2026123002      ; Serial (YYYYMMDDNN - tăng lên mỗi khi sửa file)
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
```

### 9.4. `configs/db.192.168.23` → `/etc/bind/zones/db.192.168.23` (VM1 `.130`)

```dns
$TTL    86400
@       IN      SOA     ns1.labdns.arch. admin.labdns.arch. (
                        2026123002      ; Serial (YYYYMMDDNN - tăng lên mỗi khi sửa file)
                        3600            ; Refresh (1 giờ)
                        1800            ; Retry (30 phút)
                        604800          ; Expire (7 ngày)
                        86400 )         ; Negative Cache TTL (1 ngày)

; Nameserver chính
@       IN      NS      ns1.labdns.arch.

; Bản ghi PTR
130     IN      PTR     ns1.labdns.arch.
129     IN      PTR     labdns.arch.
```

### 9.5. `configs/dhcpd.conf` → `/etc/dhcp/dhcpd.conf` (VM1 `.130`)

```text
# Cấu hình ISC DHCP Server cho mạng lab 192.168.23.0/24
default-lease-time 3600;
max-lease-time 86400;
authoritative;

subnet 192.168.23.0 netmask 255.255.255.0 {
    # Dải IP cấp động cho client (chừa .128, .129, .130 để tránh xung đột)
    range 192.168.23.150 192.168.23.200;

    option subnet-mask 255.255.255.0;
    option broadcast-address 192.168.23.255;
    option routers 192.168.23.2;

    # Option 6 & Option 15: phát tự động DNS server & search domain cho client
    option domain-name-servers 192.168.23.130;
    option domain-name "labdns.arch";
}

# Ghim cố định IP .129 cho máy chủ Nginx (.129)
host nginx-server {
    hardware ethernet 00:0c:29:5b:2a:19;
    fixed-address 192.168.23.129;
}
```

### 9.6. `configs/99-disable-stub.conf` → `/etc/systemd/resolved.conf.d/99-disable-stub.conf` (VM1 `.130`)

```ini
[Resolve]
DNSStubListener=no
```
