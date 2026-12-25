#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# migrate-root-to-lvm.sh
# Chuyen root (/) tu /dev/sda4 (partition thuong) sang LVM tren VG 'be-nuoc',
# sau do gop /dev/sda4 vao VG 'be-nuoc' de mo rong / len ~45G-50G.
#
# Cach dung:
#   Phase 1 (chay trong Ubuntu Live ISO / Rescue Environment):
#     sudo bash migrate-root-to-lvm.sh --phase1
#
#   Phase 2 (chay SAU KHI da reboot thanh cong vao root LVM moi):
#     sudo bash migrate-root-to-lvm.sh --phase2
# ==============================================================================

OLD_ROOT="/dev/sda4"
BOOT_PART="/dev/sda3"
VG_NAME="be-nuoc"
LV_NAME="root"
LV_SIZE="10G"
NEW_ROOT="/dev/${VG_NAME}/${LV_NAME}"

MNT_OLD="/mnt/old-root"
MNT_NEW="/mnt/new-root"

die() {
    echo "[ERROR] $*" >&2
    exit 1
}

confirm() {
    local msg="$1"
    read -r -p "${msg} [y/N]: " ans
    [[ "${ans,,}" == "y" || "${ans,,}" == "yes" ]] || die "Da huy thao tac."
}

require_root() {
    [[ $EUID -eq 0 ]] || die "Vui long chay script voi quyen root (sudo)."
}

phase1() {
    require_root
    echo "=== PHASE 1: Migrate ${OLD_ROOT} -> ${NEW_ROOT} ==="
    echo "Luu y: Chi chay Phase 1 trong Ubuntu Live ISO / Rescue Environment!"
    echo

    lsblk
    echo
    vgs "${VG_NAME}" || die "Khong tim thay Volume Group '${VG_NAME}'."

    local current_root_src
    current_root_src="$(findmnt -n -o SOURCE /)"
    if [[ "${current_root_src}" == "${OLD_ROOT}" ]]; then
        die "Dang boot truc tiep tu ${OLD_ROOT}! Hay boot tu Ubuntu Live ISO truoc."
    fi

    confirm "Xac nhan tao LV ${NEW_ROOT} (${LV_SIZE}) va copy toan bo ${OLD_ROOT} sang?"

    # 1. Kich hoat VG & tao LV moi (neu chua co)
    vgchange -ay "${VG_NAME}"
    if ! lvs "${NEW_ROOT}" >/dev/null 2>&1; then
        lvcreate -L "${LV_SIZE}" -n "${LV_NAME}" "${VG_NAME}"
    else
        echo "[INFO] LV ${NEW_ROOT} da ton tai, bo qua lvcreate."
    fi

    # 2. Format xfs
    confirm "Format ${NEW_ROOT} thanh xfs? (DU LIEU TREN LV NAY SE BI XOA)"
    mkfs.xfs -F "${NEW_ROOT}"

    # 3. Mount old root & new root
    mkdir -p "${MNT_OLD}" "${MNT_NEW}"
    mount "${OLD_ROOT}" "${MNT_OLD}"
    mount "${NEW_ROOT}" "${MNT_NEW}"

    # 4. Copy he thong bang rsync
    echo "[INFO] Dang rsync du lieu tu ${OLD_ROOT} sang ${NEW_ROOT}..."
    rsync -aAX --info=progress2 \
        --exclude={"/dev/*","/proc/*","/sys/*","/tmp/*","/run/*","/mnt/*","/media/*","/lost+found","/boot/*","/data/*"} \
        "${MNT_OLD}/" "${MNT_NEW}/"

    # Dam bao cac thu muc mount he thong ton tai
    mkdir -p "${MNT_NEW}"/{dev,proc,sys,tmp,run,mnt,media,boot,data}
    chmod 1777 "${MNT_NEW}/tmp"

    # 5. Cap nhat /etc/fstab tren root moi
    local new_uuid old_uuid
    new_uuid="$(blkid -s UUID -o value "${NEW_ROOT}")"
    old_uuid="$(blkid -s UUID -o value "${OLD_ROOT}")"

    cp "${MNT_NEW}/etc/fstab" "${MNT_NEW}/etc/fstab.bak.$(date +%Y%m%d%H%M%S)"
    if [[ -n "${old_uuid}" ]] && grep -q "${old_uuid}" "${MNT_NEW}/etc/fstab"; then
        sed -i "s|UUID=${old_uuid}|UUID=${new_uuid}|g" "${MNT_NEW}/etc/fstab"
    else
        sed -i "s|${OLD_ROOT}|UUID=${new_uuid}|g" "${MNT_NEW}/etc/fstab"
    fi
    echo "[INFO] Da cap nhat /etc/fstab voi UUID=${new_uuid}"

    # 6. Chroot va cap nhat initramfs + GRUB
    mount "${BOOT_PART}" "${MNT_NEW}/boot"
    for dir in /dev /dev/pts /proc /sys /run; do
        mount --bind "${dir}" "${MNT_NEW}${dir}"
    done

    echo "[INFO] Dang kiem tra lvm2, cap nhat initramfs va GRUB..."
    chroot "${MNT_NEW}" /bin/bash -e -c '
        if ! command -v lvm >/dev/null 2>&1; then
            echo "[WARN] Chua co lvm2 trong he thong moi. Hay cai: apt update && apt install -y lvm2"
            exit 1
        fi
        update-initramfs -u -k all
        update-grub
    '

    # 7. Unmount sach se
    for dir in /run /sys /proc /dev/pts /dev; do
        umount "${MNT_NEW}${dir}"
    done
    umount "${MNT_NEW}/boot"
    umount "${MNT_NEW}"
    umount "${MNT_OLD}"

    echo
    echo "[DONE] Phase 1 hoan tat!"
    echo "Bay gio hay rut ISO va REBOOT vao he thong."
    echo "Sau khi boot len, kiem tra: findmnt /  (phai la ${NEW_ROOT})"
    echo "Sau do chay: sudo bash $0 --phase2"
}

phase2() {
    require_root
    echo "=== PHASE 2: Gop ${OLD_ROOT} vao ${VG_NAME} va mo rong ${NEW_ROOT} ==="
    echo

    local current_root_src
    current_root_src="$(findmnt -n -o SOURCE /)"
    echo "Root hien tai: ${current_root_src}"

    if [[ "${current_root_src}" != *"/be--nuoc-root"* && "${current_root_src}" != "${NEW_ROOT}" ]]; then
        die "He thong CHUA boot tu ${NEW_ROOT}! Khong duoc xoa ${OLD_ROOT}."
    fi

    lsblk
    echo
    confirm "Ban da kiem tra he thong hoat dong binh thuong va muon XOA ${OLD_ROOT} de gop vao ${VG_NAME}?"

    pvcreate -ff -y "${OLD_ROOT}"
    vgextend "${VG_NAME}" "${OLD_ROOT}"
    lvextend -r -l +100%FREE "${NEW_ROOT}"

    echo
    echo "[DONE] Phase 2 hoan tat! Dung luong hien tai:"
    df -h /
    echo
    lvs
    echo
    vgs
}

usage() {
    cat <<EOF
Cach dung:
  sudo bash $0 --phase1    # Chay tu Ubuntu Live ISO de chuyen / sang LVM
  sudo bash $0 --phase2    # Chay sau khi da reboot vao LVM root de gop /dev/sda4
EOF
    exit 1
}

case "${1:-}" in
    --phase1) phase1 ;;
    --phase2) phase2 ;;
    *) usage ;;
esac
