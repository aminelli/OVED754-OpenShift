# Kubernetes: volumi emptyDir

Due Deployment dimostrano un volume `emptyDir` condiviso fra due container
di uno stesso Pod. Il Deployment su disco ha tre repliche: ciascun Pod ha
un volume separato, non condiviso con gli altri Pod.

- `emptydir-disk-demo`: usa lo storage effimero predefinito del nodo, normalmente disco.
- `emptydir-memory-demo`: usa `medium: Memory`, un filesystem tmpfs.

Il container `writer` puo scrivere in `/data`; `reader` monta lo stesso volume
in sola lettura. Il limite configurato per ogni volume e 32 MiB. Per il volume
su disco, l'applicazione del limite dipende dalla configurazione del kubelet e
il Pod puo essere espulso se lo storage effimero del nodo si esaurisce prima.
Per tmpfs, i dati scritti contano come memoria del container che li scrive;
il limite di memoria del `writer` e 64 MiB.

## Avvio

Servono `kubectl`, un cluster con almeno un nodo Linux e accesso all'immagine
`busybox:1.36.1`. I comandi usano il contesto e il namespace correnti:

```powershell
kubectl config current-context
kubectl apply -f .\emptydir-demo.yaml
kubectl rollout status deployment/emptydir-disk-demo
kubectl rollout status deployment/emptydir-memory-demo
kubectl get pods -l app=emptydir-disk-demo
kubectl get pods -l app=emptydir-memory-demo
```

## Verifica della condivisione

Selezionare un Pod per scenario e usare sempre lo stesso nome per scrittura
e lettura. Scrivere nei due volumi e leggere dal rispettivo container `reader`:

```powershell
$diskPod = (kubectl get pods -l app=emptydir-disk-demo -o json | ConvertFrom-Json).items[0].metadata.name
$memoryPod = (kubectl get pods -l app=emptydir-memory-demo -o json | ConvertFrom-Json).items[0].metadata.name
kubectl exec $diskPod -c writer -- sh -c 'echo dati-su-disco > /data/test.txt'
kubectl exec $diskPod -c reader -- cat /data/test.txt
kubectl exec $memoryPod -c writer -- sh -c 'echo dati-in-memoria > /data/test.txt'
kubectl exec $memoryPod -c reader -- cat /data/test.txt
```

I risultati attesi sono rispettivamente `dati-su-disco` e `dati-in-memoria`.
Per osservare il filesystem montato:

```powershell
kubectl exec $diskPod -c writer -- df -h /data
kubectl exec $memoryPod -c writer -- df -h /data
kubectl exec $memoryPod -c writer -- grep -F /data /proc/mounts
```

L'ultimo comando mostra un mount `tmpfs`. Lo storage predefinito dipende
dalla configurazione del nodo e non garantisce un disco fisico dedicato.

## Ciclo di vita

Un `emptyDir` sopravvive al riavvio di un container, ma non alla rimozione
del Pod. Per verificare, dopo aver scritto i file:

```powershell
kubectl exec $diskPod -c writer -- kill -TERM 1
kubectl exec $memoryPod -c writer -- kill -TERM 1
kubectl get pod $diskPod $memoryPod
```

Attendere che entrambi i Pod siano `2/2` e che la colonna `RESTARTS` mostri
almeno un riavvio per ciascuno, poi verificare che i file siano ancora leggibili:

```powershell
kubectl exec $diskPod -c reader -- cat /data/test.txt
kubectl exec $memoryPod -c reader -- cat /data/test.txt
```

Eliminare solo i due Pod selezionati. I Deployment li sostituiscono con nuovi
Pod e volumi vuoti. Per identificare i sostituti senza confonderli con le altre
repliche, annotare prima i nomi esistenti:

```powershell
$diskBefore = @((kubectl get pods -l app=emptydir-disk-demo -o json | ConvertFrom-Json).items | ForEach-Object { $_.metadata.name })
$memoryBefore = @((kubectl get pods -l app=emptydir-memory-demo -o json | ConvertFrom-Json).items | ForEach-Object { $_.metadata.name })
kubectl delete pod $diskPod $memoryPod
kubectl get pods -l app=emptydir-disk-demo
kubectl get pods -l app=emptydir-memory-demo
```

Attendere che i nuovi Pod siano `2/2`, poi individuarli escludendo i nomi
annotati e controllare i volumi:

```powershell
$newDisk = @((kubectl get pods -l app=emptydir-disk-demo -o json | ConvertFrom-Json).items | Where-Object { $_.metadata.name -notin $diskBefore })
$newMemory = @((kubectl get pods -l app=emptydir-memory-demo -o json | ConvertFrom-Json).items | Where-Object { $_.metadata.name -notin $memoryBefore })
if ($newDisk.Count -ne 1 -or $newMemory.Count -ne 1) { throw 'Attendere i sostituti o ripetere il test se altri Pod sono cambiati.' }
kubectl exec $($newDisk[0].metadata.name) -c reader -- ls -la /data
kubectl exec $($newMemory[0].metadata.name) -c reader -- ls -la /data
```

In entrambi i nuovi Pod, `test.txt` non e presente. Non usare `emptyDir` per
dati che devono sopravvivere al Pod.

## Pulizia

```powershell
kubectl delete -f .\emptydir-demo.yaml
```
