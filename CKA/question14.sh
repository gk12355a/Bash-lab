# Question 14: 
# Verify the cert-manager application which has been deployed to your cluster. 
# using kubectl create a list of all cert-manager Custom Resource 
# Definitions(CRDs) and save it to ~/resources.yaml 
# you must be kubectl's default output format 
# Do not set an output format. 
# Using kubectl, extract the documentation for subject specification field of the 
# certificate custom Resource and save it to ~/subject.yaml 
k get crds | grep cert-manager > resources.yaml
k explain certificate.spec.subject > subject.yaml


