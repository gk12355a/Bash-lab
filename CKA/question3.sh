# Question 3: 
# Setup cri-dockerd: 
# * 1. Install the Debian package 
# cri-dockerd_0.3.9.3-o.ubuntu-jammy_amd64.deb 
# Debian packages are installaed using dpkg 
# 1.	Enable and start the cri-docker service. 
# 2.	Configure these system parameters: 
# ⦁ Set net.bridge.bridge-nf-call-iptables to 1 
# ⦁ Set net.ipv6.conf.all.forwarding to 1 
# ⦁ Set net.ipv4.ip.forward to 1 
# ⦁ Set net.netfilter.nf.conntrack_max to 131072 
# Ensure these system parameter persist after a system restart and are applied to 
# the running system. 
sudo dpkg -i cri-dockerd_0.3.9.3-o.ubuntu-jammy_amd64.deb 
sudo apt-get install -f -y
sudo systemctl enable --now cri-dockerd.service cri-dockerd.socket
sudo systemctl status cri-dockerd.service cri-dockerd.socket
sudo sysctl -w net.bridge.bridge-nf-call-iptables=1
sudo sysctl -w net.ipv6.conf.all.forwarding=1
sudo sysctl -w net.ipv4.ip.forward=1
sudo sysctl -w net.netfilter.nf.conntrack_max=131072
sudo sysctl --system
