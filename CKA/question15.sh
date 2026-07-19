# Question 15: 
# An NGINX Deployment named nginx-static is running in the nginx-static namesapce. 
# it is configured using a ConfigMap named nginx-config. 
# Update the nginx-config ConfigMap to allow only TLSv1.3 connection 
# You may re-create, restart, or scale resources as necessary. 
# You can use the folowing command to test the changes. 
#curl --tls-max 1.3 https://web.k8s.local 
#curl --tls-max 1.2 https://web.k8s.local #shouldn't be open 
k scale --replicas=0 deployment nginx-static -n nginx-static
k get cm nginx-config > cm.yaml
vi cm.yaml
# change1.2 to 1.3
k apply -f cm.yaml
k scale --replicas=1 deployment nginx-static -n nginx-static