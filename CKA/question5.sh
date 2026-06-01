# Question 5:  
# Update existing Deployment synergy-leverager, adding a co-located container named sidecar using the busybox:stable image to the existing Pod. 
# The new co-located container has to run the following command: 
# # /bin/sh -c "tail n+1 -f /var/log/synergy-leverager.log" 
# Use a Volume mounted at /var/log to make the log file synergy-leverager.log available to the co-locator container. 
# Do not modify the specification of the existing container other then adding the required volume mount: 
kubectl get deployment synergy-leverager -n default -o yaml > synergy-leverager.yaml
kubectl edit deployment synergy-leverager -n default
vi synergy-leverager.yaml
# add 
containers: 
 - name: synergy-leverager
   volumeMounts:
    - name: varlog
      path: /var/log
 - name: sidecar
   image: busybox: stable
   command: 
   - /bin/sh
   - - c
   - "tail n+1 -f /var/log/synergy-leverager.log" 
   volumeMounts:
   - name: varlog
     mountPath: /var/log
kubectl apply -f synergy-leverager.yaml
kubectl get pod -n default
