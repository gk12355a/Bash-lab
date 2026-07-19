# Question 9: 
# Create a new PriorityClass named high-priority for user-workloads with a volume that is one less class than the highest existing user-defined priority class value. 
# Patch the existing Deployment busybox-logger running in the priority namespace to use the high-priority priority class. 
# Ensure that the busybox-logger deployment rolls out successfully with the new priority class set. 
# It is expected that Pods from other Deployments running in the priority namespace are evicted. 
# Do not modify other Deployments running in the priority namespace. 
kubectl get priorityclass --sort-by=value
cat << EOF >> pc.yaml
apiVersion: scheduling.k8s.io/v1
kind: PriorityClass
metadata:
 name: high-priority
value: 999
globalDefault: false
description: "asdfasfs"
EOF
kubectl apply -f high-priority.yaml
kubectl edit deployment busybox-logger -n priority
# add spec.priorityClassName: high-priority
