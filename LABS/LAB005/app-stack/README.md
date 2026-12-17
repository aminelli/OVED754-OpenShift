
```sh

# POD DATABASE MYSQL
kubectl apply -f mysql-pod.yaml

# SERVICE SU POD DATABASE MYSQL
kubectl apply -f mysql-service.yaml


# POD WEB APP
kubectl apply -f web-app-pod.yaml

# SERVICE SU POD WEB APP
kubectl apply -f web-app-service.yaml


```