#!/bin/bash

# Danh sach cac node hoac nhom node ban muon nang cap theo thu tu
NODES=("master" "master2" "master3" "route" "worker01,worker02" "worker03")

for node in "${NODES[@]}"; do
    echo -e "\n=================================================="
    echo "DANG TIEN HANH NANG CAP: $node"
    echo "=================================================="

    # Lenh ansible thuc thi cho tung node trong danh sach
    ansible-playbook -i inventory/k8s-cluster/inventory.ini --become --become-user=root upgrade-cluster.yml --limit "$node" --flush-cache

    # Kiem tra xem lenh vua chay co bi loi khong
    if [ $? -ne 0 ]; then
        echo "Co loi xay ra trong qua trinh nang cap $node. Tien trinh tu dong dung lai!"
        exit 1
    fi

    echo -e "\n--------------------------------------------------"
    echo "Da nang cap xong: $node"
    # Dong nay tao ra khoang nghi, cho ban tuong tac
    read -p "Ban co the qua tab khac de go 'kubectl get nodes' kiem tra. Nhan [ENTER] de tiep tuc nang cap node tiep theo (hoac bam Ctrl+C de huy)..."
done

echo -e "\nQUA TRINH NANG CAP TOAN BO CUM DA HOAN TAT!"
