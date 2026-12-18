Ti mostro il metodo più diretto, con il chart Bitnami. Per produzione ti conviene valutare anche un operatore (vedi in fondo).

## 1. Prerequisiti

```bash
helm version
kubectl get nodes
kubectl get storageclass
```

Serve una StorageClass di default (su OpenShift/ARO di solito c'è già).

## 2. Aggiungi il repo e crea il namespace

```bash
helm repo add bitnami https://charts.bitnami.com/bitnami
helm repo update
kubectl create namespace pg
```

## 3. File `values.yaml`

Esempio con replica (1 primary + 2 read replica):

```yaml
architecture: replication

auth:
  postgresPassword: "CambiaMi123"
  username: appuser
  password: "AppPass123"
  database: appdb
  replicationPassword: "ReplPass123"

readReplicas:
  replicaCount: 2
  persistence:
    size: 10Gi

primary:
  persistence:
    size: 10Gi
  resources:
    requests:
      cpu: 250m
      memory: 512Mi
    limits:
      cpu: "1"
      memory: 1Gi

metrics:
  enabled: false
```

Per non mettere password in chiaro, crea un Secret e referenzialo:

```bash
kubectl -n pg create secret generic pg-auth \
  --from-literal=postgres-password='CambiaMi123' \
  --from-literal=password='AppPass123' \
  --from-literal=replication-password='ReplPass123'
```

```yaml
auth:
  existingSecret: pg-auth
  username: appuser
  database: appdb
```

## 4. Installazione

```bash
helm install pg bitnami/postgresql -n pg -f values.yaml
kubectl -n pg get pods -w
```

Dovresti vedere `pg-postgresql-primary-0` e `pg-postgresql-read-0/1`.

## 5. Connessione

Servizi creati:
- `pg-postgresql-primary` → scritture
- `pg-postgresql-read` → letture

Test da un pod client:

```bash
export PGPASS=$(kubectl -n pg get secret pg-auth -o jsonpath='{.data.postgres-password}' | base64 -d)

kubectl -n pg run psql-client --rm -it --restart=Never \
  --image=docker.io/bitnami/postgresql:latest \
  --env="PGPASSWORD=$PGPASS" \
  -- psql -h pg-postgresql-primary -U postgres -c "select version();"
```

Accesso dal tuo PC:

```bash
kubectl -n pg port-forward svc/pg-postgresql-primary 5432:5432
psql -h 127.0.0.1 -U postgres
```

## 6. Verifica replica

```bash
kubectl -n pg exec -it pg-postgresql-primary-0 -- \
  env PGPASSWORD=$PGPASS psql -U postgres -c "select client_addr,state from pg_stat_replication;"
```

## 7. Upgrade e rimozione

```bash
helm upgrade pg bitnami/postgresql -n pg -f values.yaml
helm uninstall pg -n pg
kubectl -n pg delete pvc --all   # i PVC NON vengono cancellati da uninstall
```

## Note importanti

- **OpenShift/ARO**: le SCC possono bloccare i pod. Il chart Bitnami supporta `primary.podSecurityContext.enabled: false` e `containerSecurityContext.enabled: false`, così OpenShift assegna UID/GID dal range del namespace. Aggiungi anche `global.compatibility.openshift.adaptSecurityContext: auto` nei values.
- **Immagini Bitnami**: dal 2025 Bitnami ha cambiato la politica di distribuzione (immagini gratuite spostate su `bitnamilegacy`, le versioni mantenute sono nel catalogo a pagamento). Verifica che il tag nel chart sia ancora scaricabile, altrimenti imposta `image.registry`/`image.repository` su un'immagine alternativa (es. quella ufficiale `postgres` o quella di CloudNativePG).
- **Failover automatico**: il chart Bitnami in modalità `replication` **non** fa promozione automatica della replica. Se ti serve HA vera, usa un operatore.

## Alternativa consigliata per produzione: CloudNativePG

Gestisce failover, backup (anche su Azure Blob/S3), PITR e rolling update:

```bash
helm repo add cnpg https://cloudnative-pg.github.io/charts
helm upgrade --install cnpg cnpg/cloudnative-pg -n cnpg-system --create-namespace
```

```yaml
# cluster.yaml
apiVersion: postgresql.cnpg.io/v1
kind: Cluster
metadata:
  name: pg-cluster
  namespace: pg
spec:
  instances: 3
  storage:
    size: 10Gi
  bootstrap:
    initdb:
      database: appdb
      owner: appuser
```

```bash
kubectl apply -f cluster.yaml
kubectl -n pg get cluster,pods
```

Se mi dici dove lo stai installando (OpenShift Local, ARO, AKS) e se ti serve HA con failover o solo un'istanza di test, ti adatto i values.