# Question 5:  
# Update existing Deployment synergy-leverager, adding a co-located container named sidecar using the busybox:stable image to the existing Pod. 
# The new co-located container has to run the following command: 
# # /bin/sh -c "tail n+1 -f /var/log/synergy-leverager.log" 
# Use a Volume mounted at /var/log to make the log file synergy-leverager.log available to the co-locator container. 
# Do not modify the specification of the existing container other then adding the required volume mount: 
k get deployment synergy-leverager -o -yaml > synergy-leverager.yaml
vi synergy-leverager.yaml
tifm 
volumes:
- name: data
  empyDir: {}
containers:
- name: sidecar
  image: busybox:stable
  command:
  - /bin/sh
  - -c
  - "tail n+1 -f /var/log/synergy-leverager.log"
  volumeMounts:
  - name: data
    mountPath: /var/log
k apply -f synergy-leverager.yaml




