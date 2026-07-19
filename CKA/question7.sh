# Question 7: 
# 1-First create a new StorageClasss named local-path for an existing provisioner named rancher.io/local-path. 
# 2-Set volume binding mode to: WaitFroFirstCustomer 
# 3-Not setting the volume binding mode or setting it to anything other than WaitFroFirstCustomer may result in a reduced score. 
# 4-Next configure the StorageClass local-path as the default StorageClass. 
# 5-Do not modify any existing Deployment or PersistentVolumeClaims. Failure to do so may result in a reduced score. 
cat << EOF > sc.yaml
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
 name: local-path
 annotations:
  storage.kubernetes.io/is-default-class: "true"
provisioner: rancher.io/local-path
volumeBindingMode: WaitForFirstConsumer

EOF
kubectl apply -f sc.yaml    