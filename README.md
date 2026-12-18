# Bash-lab

A collection of Bash and Python automation scripts, installation guides, and lab exercises for Linux system administration, DevOps, Kubernetes (CKA), databases, message brokers, and monitoring.

## Repository Structure

```text
Bash-lab/
├── CKA/                        # Certified Kubernetes Administrator (CKA) practice scripts (question1.sh - question15.sh)
├── DB/
│   ├── MongoDB/                # MongoDB installation script (mongodb-install.sh)
│   └── MySQL/                  # MySQL setup & Master-Slave replication scripts (master.sh, slave.sh, alf.sh, manual)
├── DNS-lab/                    # DNS server lab setup script (dns-lab.sh)
├── Install-Jekins/             # Jenkins installation script (install-jenkins.sh)
├── Install-K8S/                # Kubernetes cluster setup (kubeadm, Cilium CNI, Metrics Server, NFS storage)
├── Instll-Ansible/             # Ansible installation scripts for CentOS 9 and Ubuntu
├── LPI/                        # Linux Professional Institute (LPI) setup & lab notes (combined_setup.markdown)
├── diagram/                    # Architecture diagrams (signlemaster.drawio)
├── monitor/                    # Python system monitoring scripts (monitor.py, sys_usage_monitor.py)
├── dumptiguy/                  # Practice script (q1.sh)
├── Finally/                    # Practice placeholder (q1.sh)
├── RabbitMQ-install            # RabbitMQ installation script
├── delrabbitmqqueue.sh         # Script to purge/delete RabbitMQ queues
├── update-rabbitmq-version.sh  # Script to upgrade RabbitMQ version
├── redis.sh                    # Redis installation & configuration script
├── update-k8scluster.sh        # Kubernetes cluster upgrade script
└── re.md                       # Quick CLI reference for Redis & RabbitMQ monitoring
```

## Key Components

- **Kubernetes & CKA (`Install-K8S/`, `CKA/`, `update-k8scluster.sh`)**:
  - Cluster bootstrapping with `kubeadm`, Cilium CNI networking, Metrics Server, and NFS dynamic/static storage.
  - Node maintenance (`drain-nodes.sh`, `rejoin.sh`) and cluster version upgrades.
  - 15 hands-on CKA practice scripts.
- **Databases (`DB/`)**:
  - Automated MySQL installation and Master-Slave replication setup.
  - MongoDB installation script.
- **Message Brokers & Caching (`RabbitMQ-install`, `redis.sh`, `delrabbitmqqueue.sh`, `update-rabbitmq-version.sh`)**:
  - RabbitMQ installation, version upgrades, and queue management.
  - Redis setup and CLI monitoring reference (`re.md`).
- **Automation & CI/CD (`Instll-Ansible/`, `Install-Jekins/`)**:
  - Ansible installation for CentOS 9 and Ubuntu.
  - Jenkins server installation.
- **System Administration & Monitoring (`DNS-lab/`, `LPI/`, `monitor/`)**:
  - DNS lab configuration.
  - Python-based system resource monitoring (`monitor.py`, `sys_usage_monitor.py`).

## Usage

1. Clone the repository:
   ```bash
   git clone https://github.com/gk12355a/Bash-lab.git
   cd Bash-lab
   ```
2. Review any script before running it (many scripts require `root` / `sudo` privileges and target specific Linux distributions such as Ubuntu or CentOS 9):
   ```bash
   chmod +x <script-name>.sh
   sudo ./<script-name>.sh
   ```
3. For Python monitoring scripts in `monitor/`:
   ```bash
   python3 monitor/sys_usage_monitor.py
   ```
