# Question 13: 
# Review and apply the appropriate N/W policy from the provided YAML samples. 
# Ensure that the chosen NetworkPolicy is not overly permissive, but allows 
# communication between the frontend and backend Deployments, which run in the 
# frontend and backend namespaces respectively. 
# First analyze the frontend and backend Departments to determine the specific 
# requirements for the NetworkPolicy that needs to be applied. 
# Next, examine the Network Policy YAML samples located in the ~/netpol folder 
# Do not modify or delete the provided samples. Only apply one of them. Failure to 
# comply may result in a reduce score. 
# Finally, apply the Network Policy that enables communication between the 
# frontend Deployments without being overly permissive. 
kubectl get ns
kubectl get deploy -n frontend -o wide
kubectl get pods -n frontend --show-labels
kubectl get deploy -n backend -o wide
kubectl get pods -n backend --show-labels
kubectl get svc -n backend -o wide
kubectl apply -f allow-frontend-to-backend.yaml -n backend
kubectl get networkpolicy -n backend
kubectl describe networkpolicy <name from get> -n backend
