# Question 4: 
# All WorldPress Application in the relative-fawn namespace consist of: 
# ⦁ A wordPress Deployment with 3 replicas 
# Adjust all pod resource requests as follow: 
# Devide node resources evenly across all 3 Pods. 
# ⦁ Give each Pod a fair share of CPU and memory. 
# ⦁ Add enough overhead to keep the node stable. 
# Use the exact some requests for both containers and init containers. You are not required to change any resource limits. 
# It may help to temporarily scale the WordPress Deployment to 0 replicas while updating the resource requests. 
# After updates, confirm: 
# All Pods are running and ready. 
kubectl scale --replicas=0 deployment wordPress -n relative-fawn
kubectl edit deployment wordPress -n relative-fawn
# find to containers path in yaml file and change the resource to a fair request.cpu=100m request.memory=200Mi
kubectl scale --replicas=3 deployment wordPress -n relative-fawn
