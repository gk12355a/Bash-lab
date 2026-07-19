# Question 6: Install and set up a Container Network Interface (CNI)  
kubectl get pods -A | grep "flannel|calico|cilium"
kubectl apply -f https://raw.githubusercontent.com/projectcalico/calico/v3.29.3/manifests/tigera-operator.yaml
kubectl apply -f https://raw.githubusercontent.com/projectcalico/calico/v3.29.3/manifests/customresource.yaml
kubectl get pods -n tigera-operator
kubectl get pods -A | grep calico
sudo cat << EOF >> tigera.yaml
apiVersion: operator.tigera.io/v1
kind: Installation
metadata:
 name: default
spec: 
 cni:
  type: calico
 bgp: Disabled
 calicoNetwork:
  ipPools:
   - cidr: 192.168.0.0/16
     encapsulation: VXLAN
     natOutGoing: Enabled
     nodeSelector: all()
EOF
kubectl apply -f tigera.yaml
cat << EOF > deny.yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
 name: allow
spec: 
 podSelector: {}
 ingress:
  - {}
 policyTypes:
  - Ingress
  - Egress 
EOF
kubectl run test1 --image=busybox
kubectl run test2 --image=busybox
kubectl exec test1 -- ping -c 4 $(kubectl get pod test2 -o jsonpath='{.status.podIP}')