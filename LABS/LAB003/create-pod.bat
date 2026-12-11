@echo off

kubectl apply -f pod.yaml

kubectl get pods -n corso

kubectl describe pods podtest -n corso


kubectl port-forward pod/podtest 5701:5701 -n corso

kubectl exec -it podtest -n corso -- /bin/sh

kubectl logs podtest -n corso


REM Debug

kubectl apply -f pod-debug.yaml
kubectl exec -it poddebug -n corso -- /bin/bash