@echo off

kubectl apply -f pod.yaml

kubectl get pods -n corso

kubectl describe pods podtest -n corso