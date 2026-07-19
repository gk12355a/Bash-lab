# Question 11: 
# Create a PersistentVolumeClaim (PVC) named mariadb in the mariadb namespace with the following specifications 
# Access Mode: ReadWriteOnce 
# Size: 250mi 
# There is only one existing PersistentVolume 
# Edit the MariaDB Deployment file located at ~/	 to use PVC you created in the previous step. 
cat << EOF >> pvc.yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
 name: mariadb
 namespace: mariadb
spec:
 accessModes:
 - ReadWriteOnce
 resources:
  requests:
   storage: 250Mi
 volumeName: 
EOF
kubectl apply -f pvc.yaml
vi mariadb-deployment.yaml
# tìm claimName: -> claimName: mariadb
kubectl apply -f mariadb-deployment.yaml