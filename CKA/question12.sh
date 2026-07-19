# Question 12: 
# First create a gateway named web-gateway with hostname gateway.web.k8s.local that maintain the existing TLS and listener configuration from the existing ingress resource named web. 
# Next, create an HTTPRoute named web-route with hostname gateway.web.k8s.local that maintains the existing routing rules from the current ingress resource named web. 
# You can test your Gateway API configuration with the following command: 
# curl https://gateway.web.k8s.local 
# finaly, Delete the existing ingress resource named web 
kubectl get gatewayclass
kubectl get svc
kubectl get secret
cat << EOF > gw.yaml
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: web-gateway
spec:
  gatewayClassName: nginx
  listeners:
  - name: https
    protocol: HTTPS
    port: 443
    hostname: "gateway.web.k8s.local"
    tls: 
     mode: Terminate
     certificateRefs:
     - kind: Secret
       name: web-tls
cat << EOF > httpRoute.yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: web-route
spec:
  parentRefs:
  - name: web-gateway
  hostnames:
  - "gateway.web.k8s.local"
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /
    backendRefs:
    - name: web-svc
      port: 8080
EOF
kubectl apply -f gw.yaml
kubectl apply -f httpRoute.yaml
kubectl delete ingress web