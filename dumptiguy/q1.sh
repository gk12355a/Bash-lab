cat << EOF > pvc.yaml
apiVersion: v1
kind: PersistantVolumeClaim
metadata:
 name: mariadb
 namespace: mariadb
spec: 
 accessMode: ReadWriteOnce
 volumeMode: FileSystem
 resources:
  requests:
   storage: 250Mi
EOF
k apply -f pvc
vi mariadb-deployment
tim claimName: mariadb