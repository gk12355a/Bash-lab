# Question 8: 
# Reconfigure the existing Deployment front-end in namespace spline-reticulator to 
# expose port 80/tcp of the existing container nginx. 
# Create a new service named front-end-svc exposing the container port80/tcp 
# Configure the new service to also expose the indivisual Pods via a NodePort 
kubectl edit deployment front-end -n spline-reticulator
#find ports and add
# ports:
#    - containerPort: 80
cat << EOF > svc.yaml
apiVersion: v1
kind: Service
metadata:
 name: front-end-svc
 namespace: spline-reticulator
spec:
 type: NodePort
 selector:
  app: front-end
 ports:
  - protocol: TCP
    port: 80
    targetPort: 80
EOF
kubectl apply -f svc.yaml
