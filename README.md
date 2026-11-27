# Nalbur Stok on Kubernetes (HW-3)

The HW-2 app (ASP.NET Core API + React + PostgreSQL) described for Kubernetes.
All manifests are in [`k8s/`](k8s/). I tested them in a local k3s cluster (Colima). The same steps work in a Killercoda Kubernetes playground after the images are pushed to Docker Hub.

## What is in `k8s/`

| File | What it creates |
|---|---|
| `00-namespace.yaml` | Namespace `nalbur` |
| `10-configmap.yaml` | ConfigMap `nalbur-config`: shop name, critical stock level, seed flag, database name/user/host, nginx upstream |
| `20-db.yaml` | Service `db` + StatefulSet `db` (`postgres:17.6`) with a 1Gi PersistentVolumeClaim |
| `30-app.yaml` | Service `app` + Deployment `app` (`hfurkank/nalbur-api:1.1.0`) |
| `40-web.yaml` | Service `web` (NodePort 30080) + Deployment `web` (`hfurkank/nalbur-web:1.0.0`, 2 replicas) |
| `examples/secret.example.yaml` | Only an example. Not applied, the real Secret is created with a command |

The Secret `nalbur-db` (key `POSTGRES_PASSWORD`) is **not** in Git and not in any image.
The API gets its connection string from `Host=$(DB_HOST);...;Password=$(POSTGRES_PASSWORD)`, which Kubernetes fills in from the ConfigMap and the Secret.

Every container has a pinned image tag, requests and limits for CPU and memory, and readiness and liveness probes:

| Container | Readiness | Liveness | Requests | Limits |
|---|---|---|---|---|
| `db` (postgres) | `pg_isready` | `pg_isready` | 100m / 256Mi | 500m / 512Mi |
| `app` (API) | `GET /health` (checks the database too) | `GET /health/live` (process only) | 100m / 128Mi | 500m / 384Mi |
| `web` (nginx) | `GET /healthz` | `GET /healthz` | 25m / 32Mi | 200m / 64Mi |

`app` also has a startup probe (up to 60 s for the migrations) and an init container that waits for `db`.
For HW-3 I added the endpoint `/health/live` to the API (version 1.1.0), so the liveness probe does not depend on the database.

## How to apply

1. Get a cluster:
   - **Local (what I used):** `colima start hw3 --kubernetes`, then build the images inside it: `docker --context colima-hw3 build -t hfurkank/nalbur-api:1.1.0 ./backend` and `docker --context colima-hw3 build -t hfurkank/nalbur-web:1.0.0 ./frontend`. k3s uses the same Docker, so no registry is needed.
   - **Killercoda:** first push the images from my computer (`docker login`, then `./push-images.sh`), then open a Kubernetes playground and `git clone` this repo there.
2. Create the namespace and the Secret. The password is only a demo value:
   ```bash
   kubectl apply -f k8s/00-namespace.yaml
   kubectl -n nalbur create secret generic nalbur-db --from-literal=POSTGRES_PASSWORD='demo-pass-123'
   ```
3. Check for typing mistakes, then apply everything:
   ```bash
   kubectl apply --dry-run=client -f k8s/
   kubectl apply -f k8s/
   ```
4. Clean up: `kubectl delete namespace nalbur`

## How to check

```bash
kubectl -n nalbur get pods -w                        # wait until all are 1/1 Running
kubectl -n nalbur get pods,svc,pvc
kubectl -n nalbur describe pod -l app.kubernetes.io/name=app
kubectl -n nalbur port-forward svc/web 3080:80       # then in a second terminal:
curl localhost:3080/health                           # {"status":"healthy","checks":{"database":"healthy"}}
curl localhost:3080/api/info                         # shopName from the ConfigMap, version 1.1.0
curl localhost:3080/api/products
```

In Killercoda the web app also opens from the menu **Traffic / Ports**, port `30080` (the NodePort).

## What I saw

- All four Pods (`db-0`, `app`, two `web`) became `1/1 Running` with 0 restarts. The PVC `pgdata-db-0` was `Bound` to the default StorageClass.
- `/health` returned `healthy`, `/api/info` showed the shop name from the ConfigMap and version `1.1.0`, and `/api/products` listed the seed products from PostgreSQL.
- **Readiness test:** I stopped the database with `kubectl -n nalbur scale statefulset/db --replicas=0`. After a few seconds the `app` Pod went to `0/1 Running` but its RESTARTS stayed `0`. Readiness took it out of the Service and liveness did not restart it, because `/health/live` does not check the database. After `--replicas=1` it went back to `1/1` by itself and the same products were still there (they are on the PVC).
- **Bonus:** see [ANSWERS.md](ANSWERS.md#bonus-removing-the-readiness-probe).

Screenshots are in [SCREENSHOTS.md](SCREENSHOTS.md).

## Running with Docker Compose (HW-2, still works)

`cp .env.example .env && docker compose up -d --build`, then open http://localhost:3000.
