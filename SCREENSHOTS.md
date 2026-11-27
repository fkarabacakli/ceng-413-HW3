# Screenshots

All screenshots are from my local k3s cluster (Colima, context `colima-hw3`).

**`kubectl get pods`:** all Pods are `1/1 Running` with 0 restarts in the namespace `nalbur`. Below: the three Services (`web` is NodePort 30080) and the PVC `pgdata-db-0` (Bound):

![kubectl get pods](docs/pics/hw3-01-get-pods.png)

**`kubectl describe` of the `app` Pod:** image tag, ConfigMap and Secret in the environment, probes, requests and limits, and the Events:

![kubectl describe pod app](docs/pics/hw3-02-describe-app.png)

**Readiness test:** with the database stopped, the `app` Pod is `0/1` but has 0 restarts (readiness took it out of the Service, liveness did not restart it). After the database comes back, it is `1/1` again by itself:

![readiness test](docs/pics/hw3-03-readiness.png)
