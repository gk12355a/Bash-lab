# Question 2:  
# 1- Create a new ingress resource as follows: 
# Name: echo 
# namespace: sound-repeater 
# Exposing Service schoserver-service on 
# http://example.org/echo using Service port 8080 
# The availability of service schoserver-service can be checked using the 
# following command which should return 200. 
cat << EOF > ing.yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
 name: echo
 namespace: sound-repeater
spec:
 rules:
 - host: example.org
   http:
    paths:
     - path: /echo
       pathType: Prefix
       backend:
        service:
         name: schoserver-service
         port:
          number: 8080
EOF
kubectl apply -f ing.yaml
