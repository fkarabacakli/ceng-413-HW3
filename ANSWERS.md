# HW-3 Answers

## 1. What is the difference between a readiness and a liveness probe?

A readiness probe asks: "can this Pod get traffic now?" If it fails, Kubernetes removes the Pod from the Service endpoints, but the container keeps running. When the probe passes again, the Pod gets traffic again.
A liveness probe asks: "is this container still alive?" If it fails, the kubelet kills the container and starts it again.
In my app the readiness probe is `/health`, which also checks PostgreSQL, and the liveness probe is `/health/live`, which only checks that the API process answers. When I stopped the database, the `app` Pod became `0/1` (not ready) but it was not restarted. Restarting would not fix a missing database, it would only add more restarts. When the database came back, the Pod became ready again by itself.

## 2. Why is a Secret not the same as encryption?

The values in a Secret are only base64 encoded. Base64 is an encoding, not encryption, so anyone who can read the Secret can decode it with one command: `kubectl -n nalbur get secret nalbur-db -o jsonpath='{.data.POSTGRES_PASSWORD}' | base64 -d`.
Also, by default the Secret is stored in etcd without encryption, and inside the Pod the password is a normal environment variable, so anyone who can `kubectl exec` into the Pod can see it.
What a Secret gives me is separation: the password is not in the image and not in Git, and access to Secrets can be limited with RBAC. Real protection needs RBAC, encryption at rest for etcd, or an external secret manager.

## 3. What happens when a container crosses its memory limit?

Memory cannot be slowed down like CPU, so the Linux kernel kills the process (OOM killer). Kubernetes shows the container as `OOMKilled` (exit code 137) and restarts it according to the restart policy. If it happens again and again, the Pod goes into `CrashLoopBackOff` with longer and longer waits.
CPU is different: a container that uses more CPU than its limit is only throttled (slowed down), it is not killed.
This is why I gave the API a memory limit of 384Mi, with enough space above its normal use, and a smaller request (128Mi) that the scheduler uses to pick a node.

## Bonus: removing the readiness probe

I removed the readiness probe from the running Deployment (`kubectl -n nalbur patch deployment app --type=json -p='[{"op":"remove","path":"/spec/template/spec/containers/0/readinessProbe"}]'`) and stopped the database again:

| | With readiness probe | Without readiness probe |
|---|---|---|
| `app` Pod while the database is down | `0/1 Running`, out of the Service | `1/1 Running`, still in the Service |
| `GET /api/products` through `web` | `502` from nginx (no ready backend) | `500` from the API (it tries the database and fails) |
| Restarts | 0 | 0 |

Without readiness, Kubernetes thinks the Pod is fine and keeps sending users to it, and every request fails inside the app. The same happens during a rolling update: a new Pod gets traffic as soon as the container starts, before the API can really answer.
With one replica the user gets an error in both cases, but with readiness the error comes fast from nginx and the broken Pod gets no requests. With two or more replicas, readiness would send the traffic only to the healthy Pods, and the users would not see an error at all.
After the test I applied `k8s/30-app.yaml` again to bring the probe back.
