# PV statico + PVC + Pod

Esempio con **hostPath** (va bene per lab/CRC; per produzione sostituisci il blocco `hostPath` con NFS, local, CSI, ecc.).

```yaml
# 1) PersistentVolume statico
apiVersion: v1
kind: PersistentVolume
metadata:
  name: pv-demo
  labels:
    app: demo
spec:
  capacity:
    storage: 5Gi
  accessModes:
    - ReadWriteOnce
  persistentVolumeReclaimPolicy: Retain
  storageClassName: manual          # etichetta usata per il binding con la PVC
  volumeMode: Filesystem
  hostPath:
    path: /mnt/data/pv-demo
    type: DirectoryOrCreate
---
# 2) PersistentVolumeClaim
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: pvc-demo
  namespace: corso
spec:
  accessModes:
    - ReadWriteOnce
  storageClassName: manual          # deve coincidere con quella del PV
  resources:
    requests:
      storage: 5Gi
  selector:                         # opzionale: lega a un PV specifico tramite label
    matchLabels:
      app: demo
---
# 3) Pod che usa la PVC
apiVersion: v1
kind: Pod
metadata:
  name: pod-demo
  namespace: corso
spec:
  containers:
    - name: app
      image: registry.access.redhat.com/ubi9/ubi-minimal:latest
      command: ["sh", "-c", "echo 'ciao' >> /data/test.txt; sleep 3600"]
      volumeMounts:
        - name: storage
          mountPath: /data
  volumes:
    - name: storage
      persistentVolumeClaim:
        claimName: pvc-demo
```

## Applicazione e verifica

```bash
oc new-project corso        # oppure: kubectl create namespace corso
kubectl apply -f pv-pvc-pod.yaml

kubectl get pv,pvc -n corso
kubectl get pod pod-demo -n corso
kubectl exec -n corso pod-demo -- cat /data/test.txt
```

Il PV deve risultare `Bound` al PVC.

## Varianti per il blocco del PV

**NFS** (RWX):
```yaml
  accessModes: [ReadWriteMany]
  nfs:
    server: 192.168.1.10
    path: /export/pv-demo
```

**Local PV** (richiede `nodeAffinity`):
```yaml
  local:
    path: /mnt/disks/ssd1
  nodeAffinity:
    required:
      nodeSelectorTerms:
        - matchExpressions:
            - key: kubernetes.io/hostname
              operator: In
              values: [nome-nodo]
```

## Note

- Il binding avviene se coincidono `storageClassName`, `accessModes` e la capacità richiesta è ≤ a quella del PV.
- Con `storageClassName: ""` (stringa vuota) la PVC ignora la StorageClass di default e si lega solo a PV senza classe.
- `Retain`: dopo l'eliminazione della PVC il PV passa a `Released` e va ripulito/riciclato a mano (rimuovi `claimRef`).
- Su **OpenShift/CRC** l'hostPath può essere bloccato dalle SCC: potrebbe servire `oc adm policy add-scc-to-user privileged -z default -n corso`, oppure usare NFS/local PV. Inoltre, nel CRC il path va creato nel nodo (`crc ssh`) e con i permessi corretti/SELinux (`chcon -Rt container_file_t /mnt/data/pv-demo`).