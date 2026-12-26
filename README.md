# istio-springboot-demo

A local, deliberately small online-shop example: **10 independently deployable Spring Boot microservices**, 10 Kubernetes Services, 10 service accounts, and 11 Deployments/Pods (pricing has v1 and v2 replicas). There are 10 Maven child modules and no shared service. Istio infrastructure is separate.

## 1. Architecture

A service mesh manages network communication between workloads. Spring applications still call plain HTTP Kubernetes DNS addresses; the injected Envoy sidecars intercept that traffic and implement routing, resilience, encryption and access control. The Istio control plane (istiod) distributes rules and certificates to the proxies.

```mermaid
flowchart LR
    User["curl on your laptop"] --> G["Istio ingress gateway"]
    G --> C(customer-service)
    G --> CA(catalog-service)
    G --> I(inventory-service)
    G --> CT(cart-service)
    G --> O(order-service)
    G --> R(recommendation-service)
    CA --> P["pricing-service (v1 or v2)"]
    CA --> I
    O --> C
    O --> I
    O --> PA(payment-service)
    O --> S(shipping-service)
    O --> N(notification-service)
    R --> CA
    classDef app fill:#e6f2ff,stroke:#3874ae,color:#111
    class C,CA,P,I,CT,O,PA,S,N,R app
```

The listed arrows are actual calls. Each app Pod has an application container and an Envoy sidecar. On an internal call the path is caller app → caller Envoy → destination Envoy → destination app. The gateway is the entry proxy, not a Spring Boot service.

| Service | REST endpoints (port 8080) | Calls |
|---|---|---|
| customer-service | GET /customers/{id} | none |
| catalog-service | GET /catalog/products; GET /catalog/products/{id}?mode=normal | pricing, inventory (detail only) |
| pricing-service | GET /prices/{id}; GET /prices/{id}/flaky (requires x-demo-id) | none |
| inventory-service | GET /inventory/{id}?delayMs=0 | none |
| cart-service | POST /carts; GET /carts/{id} | none |
| order-service | POST /orders; GET /orders/{id} | customer, inventory, payment; shipping when approved; notification |
| payment-service | POST /payments | none |
| shipping-service | GET /shipments/{orderId} | none |
| notification-service | POST /notifications | none |
| recommendation-service | GET /recommendations/{customerId} | catalog detail → pricing + inventory |

All services expose GET /actuator/health, /actuator/health/liveness and /actuator/health/readiness. Actuator routes are not exposed at ingress. All inter-service calls use HTTP port 8080 with service-name.istio-demo.svc.cluster.local, a 1-second connection timeout and a 5-second application read timeout. The recommendation call may time out if multiple dependencies are slow; the lab uses bounded sample delays.

Sample IDs: c1 = Ananya, c2 = Ravi, p1 = Keyboard (₹1000, stock 12), p2 = Headphones (₹1500, stock 3). Pricing v2 returns a 10% discount and version "v2", configured using SERVICE_VERSION. Same source and jar, separate image tag/deployment; one Kubernetes pricing Service selects both versions. No eleventh Spring module.

**Demo-only limitations:** data lives in memory and disappears on restart. Cart/order use one replica and are not shared across Pods. Stock lookup does not reserve or decrement stock; orders are not transactions and notifications are only logs. No real payment information is accepted or processed. HTTP ingress, wildcard demo host, intentional delay/flaky controls, small resource limits and optional unauthenticated sample dashboards are for local use only. Do not expose this cluster publicly. No external database, account or paid service is required.

## 2. Versions and prerequisites

Reference versions pinned for reproducibility (not necessarily the latest of each):

| Component | Version |
|---|---|
| Java compiler/runtime | Eclipse Temurin 21.0.13.1+2 LTS (Java release 21) |
| Spring Boot | 3.5.16 |
| Maven | 3.9.16 |
| Docker Engine | 28.3.3 reference; Linux-container mode, or compatible Docker Desktop |
| kind | 0.29.0 |
| Kubernetes node + kubectl | 1.33.1 |
| Istio / istioctl | 1.32.2 (sidecar mode) |
| Non-mesh curl test | curlimages/curl:8.12.1 |
| Optional dashboards | manifests from Istio 1.32.2 release |

Spring Boot 3.5.16 is the final open-source 3.5 release; OSS maintenance for that branch has ended. It meets the requested 3.x constraint for local education; use a supported branch in real deployments. Istio 1.32 supports Kubernetes 1.33–1.37. The pinned kind node image is a known version from the kind 0.29.0 release, not a promise of ongoing Kubernetes support. The runtime base image supports both Linux arm64 and amd64. Docker Engine is a reference version, not embedded or pinned by the app; existing compatible Docker Desktop can be used.

Official references:
- https://spring.io/blog/2026/06/25/spring-boot-3-5-16-available-now/
- https://docs.spring.io/spring-boot/3.5/system-requirements.html
- https://maven.apache.org/docs/history
- https://github.com/kubernetes-sigs/kind/releases/tag/v0.29.0
- https://istio.io/latest/docs/releases/supported-releases/
- https://istio.io/latest/news/releases/1.32.x/announcing-1.32.2/
- https://istio.io/latest/docs/reference/config/networking/destination-rule/

Prerequisites: Docker running, JDK 21, Maven, Bash, curl, jq, kind, kubectl and istioctl. Allocate around 6–8 GB RAM and 4 CPUs to Docker (8 GB recommended if running all optional dashboards). Keep 15–20 GB free disk. First build needs internet to retrieve dependencies and images. On a MacBook Air M2 use ARM64 binaries and images; don't force linux/amd64.

### Install local tools (macOS or Linux)

Install Docker Desktop (Mac) or Docker Engine (Linux) using the official distribution; launch it and verify:

```bash
docker version
docker info
```

Install Eclipse Temurin 21.0.13.1+2 from https://adoptium.net/temurin/releases/ (select Java 21 and native CPU). On Mac you can also use Homebrew for a Java 21 release and jq:

```bash
brew install --cask temurin@21
brew install jq
export JAVA_HOME=$(/usr/libexec/java_home -v 21)
export PATH="$JAVA_HOME/bin:$PATH"
java -version
javac -version
```

Linux users should install jq with their OS package manager and set JAVA_HOME to the JDK installation. The project requires Java 21 (not merely a JRE). In the repository root, install exact CLI tool versions locally:

```bash
mkdir -p .tools/bin
OS=$(uname -s | tr '[:upper:]' '[:lower:]')
case "$(uname -m)" in
  arm64|aarch64) ARCH=arm64 ;;
  x86_64|amd64) ARCH=amd64 ;;
  *) echo "Unsupported architecture"; exit 1 ;;
esac

curl -fL https://repo.maven.apache.org/maven2/org/apache/maven/apache-maven/3.9.16/apache-maven-3.9.16-bin.tar.gz -o .tools/maven.tgz
tar -xzf .tools/maven.tgz -C .tools
curl -fL "https://kind.sigs.k8s.io/dl/v0.29.0/kind-${OS}-${ARCH}" -o .tools/bin/kind
curl -fL "https://dl.k8s.io/release/v1.33.1/bin/${OS}/${ARCH}/kubectl" -o .tools/bin/kubectl
chmod +x .tools/bin/kind .tools/bin/kubectl

# Official Istio distribution (includes optional dashboard manifests).
(cd .tools && curl -fsSL https://istio.io/downloadIstio | ISTIO_VERSION=1.32.2 sh -)
export PATH="$PWD/.tools/bin:$PWD/.tools/apache-maven-3.9.16/bin:$PWD/.tools/istio-1.32.2/bin:$PATH"
mvn -version
kind version
kubectl version --client
istioctl version --remote=false
```

The PATH export must be repeated in each new terminal if these tools are not installed globally. Execute subsequent commands from the repository root.

## 3. Build, install and deploy

### Lesson 1 — create the cluster and install Istio

```bash
kind create cluster --name istio-demo --config kind/cluster.yaml \
  --image kindest/node:v1.33.1@sha256:050072256b9a903bd914c0b2866828150cb229cea0efe5892e2b644d5dd3b34f \
  --wait 5m
kubectl config use-context kind-istio-demo
kubectl get nodes
istioctl install --set profile=demo -y
kubectl -n istio-system get pods
kubectl -n istio-system rollout status deployment/istiod --timeout=300s
kubectl -n istio-system rollout status deployment/istio-ingressgateway --timeout=300s
```

Observe a Ready node, Running istiod and ingressgateway. The demo profile installs sidecar-mode infrastructure; an egress gateway may also appear. The kind LoadBalancer service may stay Pending because a local cluster has no cloud load balancer: port-forwarding works regardless.

### Lesson 2 — Maven build and Docker images

```bash
bash scripts/build-images.sh
bash scripts/load-images.sh
docker images 'istio-demo/*'
```

The first script runs `mvn -B -ntp clean verify` (compiles, tests, packages) and builds 10 images with module-specific Dockerfiles; tags the pricing image again as v2. The second loads 11 tags into kind's internal container runtime. No registry push or Docker Hub account is needed. The image names and tags match the deployments.

Equivalent manual steps:

```bash
mvn -B -ntp clean verify
for service in customer catalog pricing inventory cart order payment shipping notification recommendation; do
  docker build -t "istio-demo/${service}-service:v1" "${service}-service"
  kind load docker-image "istio-demo/${service}-service:v1" --name istio-demo
done
docker tag istio-demo/pricing-service:v1 istio-demo/pricing-service:v2
kind load docker-image istio-demo/pricing-service:v2 --name istio-demo
```

### Lesson 3 — automatic sidecar injection, workloads and ingress

```bash
bash scripts/deploy.sh
kubectl get namespace istio-demo --show-labels
kubectl -n istio-demo get deployments
kubectl -n istio-demo get services
kubectl -n istio-demo get pods -L app,version
kubectl -n istio-demo get pods -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.spec.containers[*].name}{"\n"}{end}'
istioctl proxy-status
istioctl analyze -n istio-demo
```

The namespace file contains label istio-injection=enabled. The webhook adds istio-proxy when a Pod is created. Expect **10 ClusterIP Services, 11 deployments and 11 Pods at 2/2 READY**; the second pricing Pod is not a new microservice. Each Pod lists containers app and istio-proxy. Istio's init container is not a third running container. proxy-status should show the proxies synced. If injection was enabled after creating Pods, recreate them with a rollout restart.

Health endpoint verification in a separate terminal (no public actuator route):

```bash
kubectl -n istio-demo port-forward svc/customer-service 18080:8080
# in another terminal:
curl -fsS http://127.0.0.1:18080/actuator/health/readiness
# Expected: {"status":"UP"}
```

Stop the health port-forward with Ctrl+C. Now expose the gateway locally. Run this in a dedicated terminal and leave it running through the remaining lessons:

```bash
kubectl -n istio-system port-forward svc/istio-ingressgateway 8088:80
```

In your command terminal:

```bash
export BASE=http://127.0.0.1:8088
curl -fsS "$BASE/customers/c1" | jq
curl -fsS "$BASE/catalog/products/p1" | jq
curl -fsS "$BASE/recommendations/c1" | jq
bash scripts/smoke-test.sh
```

Representative catalog response:

```json
{
  "product": {"id":"p1","name":"Keyboard"},
  "price": {"productId":"p1","amount":1000.00,"currency":"INR","version":"v1","attempt":1},
  "inventory": {"productId":"p1","available":12}
}
```

The Istio Gateway accepts HTTP connections, while the ingress VirtualService maps URL prefixes to real Kubernetes Services without rewriting the paths. The pricing VirtualService is mesh-only and initially sends everything to v1.

### Create a cart and an order

```bash
CART_ID=$(curl -fsS -H 'Content-Type: application/json' \
  -d '{"customerId":"c1","items":[{"productId":"p1","quantity":2}]}' \
  "$BASE/carts" | jq -r .id)
curl -fsS "$BASE/carts/$CART_ID" | jq

ORDER_ID=$(curl -fsS -H 'Content-Type: application/json' \
  -d '{"customerId":"c1","productId":"p1","quantity":2,"decline":false}' \
  "$BASE/orders" | jq -r .id)
curl -fsS "$BASE/orders/$ORDER_ID" | jq
curl -fsS -H 'Content-Type: application/json' \
  -d '{"customerId":"c1","productId":"p1","quantity":1,"decline":true}' "$BASE/orders" | jq
kubectl -n istio-demo logs deployment/notification-service-v1 -c app --tail=20
```

The successful order has status CONFIRMED, APPROVED payment, PREPARING shipment and LOGGED notification. The simulated decline returns a created order with status DECLINED and shipment NOT_CREATED. Unknown IDs return 404; insufficient stock returns 409; invalid requests return 400. No real payment or shipment occurs.

## 4. Guided Istio labs

Run sequentially; do not apply the entire istio/labs directory at once. Several files deliberately replace the same pricing-routing VirtualService (same name/namespace). Wait a few seconds for proxy configuration propagation after each kubectl apply/delete. Use `istioctl analyze -n istio-demo` whenever changing routing. All response examples are representative, not guaranteed exact timings.

### Lesson 4 — canary release and promotion (VirtualService + DestinationRule)

A DestinationRule defines named subsets (versions) of one Kubernetes Service. A VirtualService chooses which subset receives a request. No application rebuild or Kubernetes Service change is needed.

```bash
kubectl apply -f istio/labs/01-canary.yaml
sleep 5
for i in $(seq 1 100); do
  curl -fsS "$BASE/catalog/products/p1" | jq -r .price.version
done | sort | uniq -c
kubectl -n istio-demo get virtualservice pricing-routing -o yaml
kubectl -n istio-demo get destinationrule pricing-subsets -o yaml
```

Expected roughly 80 v1 responses (₹1000) and 20 v2 responses (₹900), not an exact quota. Version selection is probabilistic. An example 100-request result is 79 v1 and 21 v2. The pricing Service still has two endpoint Pods but traffic is controlled at the caller sidecar. Recommendation → catalog sees the same distribution.

Promote, verify, then roll back:

```bash
kubectl apply -f istio/labs/02-promote.yaml
sleep 5
curl -fsS "$BASE/catalog/products/p1" | jq .price
# Expect version v2, amount 900.
kubectl apply -f istio/base/30-pricing-stable.yaml
sleep 5
curl -fsS "$BASE/catalog/products/p1" | jq .price
# Expect version v1, amount 1000.
```

### Lesson 5 — timeouts and retries

A timeout bounds waiting. A retry lets Envoy repeat an idempotent GET after a temporary failure. Do not blindly retry POSTs that change state.

Before applying the lab, mode=slow calls pricing with a 2-second simulated delay and succeeds; mode=flaky intentionally returns 503 on its first attempt. The gateway and stable pricing rule explicitly disable retries so the baseline is visible.

```bash
curl -sS -o /dev/null -w 'status=%{http_code} seconds=%{time_total}\n' "$BASE/catalog/products/p1?mode=slow"
curl -sS -o /dev/null -w 'status=%{http_code}\n' "$BASE/catalog/products/p1?mode=flaky"
# Expected: 200 after ~2 seconds; then 503.

kubectl apply -f istio/labs/03-timeout-retry.yaml
sleep 5
curl -sS -w '\nstatus=%{http_code} seconds=%{time_total}\n' "$BASE/catalog/products/p1?mode=slow"
curl -fsS "$BASE/catalog/products/p1?mode=flaky" | jq .price

# reset
kubectl apply -f istio/base/30-pricing-stable.yaml
sleep 5
```

Expected slow path: HTTP 504 from catalog in about 0.75–1 second, because its caller Envoy stops waiting at 750ms even though the application read timeout is 5s. The exact latency includes overhead. Flaky path: HTTP 200 and price.attempt=2; pricing remembers a unique demo ID forwarded by catalog and deliberately fails on the first attempt. The GET-only flaky route has up to two retries after the initial request, 700ms per attempt and a 2s overall limit. No application retry loop was added. If the overloaded laptop misses timing windows, rerun when Pods are idle.

### Lesson 6 — circuit breaking (connection pool)

A circuit breaker protects a destination from too many outstanding requests. The inventory policy permits one upstream connection, one pending request and one active request per upstream proxy cluster. For a distinct exercise use gateway → inventory directly; the gateway route disables retry. Each request sleeps 2 seconds on inventory, making saturation visible.

```bash
# Baseline: a few concurrent requests should normally all succeed.
for i in $(seq 1 4); do
  curl -sS --max-time 20 -o /dev/null -w '%{http_code}\n' "$BASE/inventory/p1?delayMs=2000" &
done
wait
kubectl apply -f istio/labs/04-circuit-breaker.yaml
sleep 5
for i in $(seq 1 12); do
  curl -sS --max-time 20 -o /dev/null -w '%{http_code}\n' "$BASE/inventory/p1?delayMs=2000" &
done
wait
```

Expect a mix of 200 and 503 (typically most 503 while the first one or two complete). Exact concurrency and counts vary; this is connection/queue protection, not an application "open/half-open" state machine. Inspect the ingress proxy's overflow counters:

```bash
kubectl -n istio-system exec deployment/istio-ingressgateway -c istio-proxy -- \
  pilot-agent request GET stats | grep 'inventory-service' | grep -E 'overflow|upstream_rq_503'
kubectl delete -f istio/labs/04-circuit-breaker.yaml
sleep 5
curl -fsS "$BASE/inventory/p1" | jq
```

If all responses are 200, ensure the port-forwarded connection permits parallel curl processes, wait for the policy to sync, and try again with 20–24 processes. Inspect counters even if timing varies. Circuit-breaking limits apply independently in each caller proxy.

### Lesson 7 — controlled fault injection

Fault injection deliberately introduces a failure without editing the target application. Only catalog → pricing requests with x-demo-fault: abort are affected. Catalog forwards this demo header explicitly; the mesh rule returns a synthetic HTTP 503 at the caller proxy before reaching pricing. Requests without the header work.

```bash
kubectl apply -f istio/labs/05-fault.yaml
sleep 5
curl -sS -i -H 'x-demo-fault: abort' "$BASE/catalog/products/p1"
curl -fsS "$BASE/catalog/products/p1" | jq .price
kubectl apply -f istio/base/30-pricing-stable.yaml
sleep 5
```

Expect HTTP 503 for the header request; regular request returns v1. Catalog propagates the upstream status and error message. Fault injection is isolated from the timeout/retry exercise (do not combine faults and retries on the same route). This header is demo-only.

### Lesson 8 — strict mutual TLS

Mutual TLS (mTLS) means both sides authenticate with workload certificates and traffic between proxies is encrypted. Istio's automatic mTLS already selects TLS for meshed destinations; strict mode additionally refuses plaintext inbound traffic. The public gateway still uses HTTP on localhost only.

Before strict, a non-mesh Pod should be able to call inventory in the default permissive mode (image pull may take a moment). This temporary curl Pod is not a Spring Boot service.

```bash
kubectl -n default run plain-before --restart=Never --rm -i \
  --image=curlimages/curl:8.12.1 \
  --overrides='{"metadata":{"annotations":{"sidecar.istio.io/inject":"false"}}}' \
  --command -- curl -fsS --max-time 5 http://inventory-service.istio-demo.svc.cluster.local:8080/inventory/p1
# Expected: JSON stock.
kubectl apply -f istio/labs/06-strict-mtls.yaml
sleep 5
curl -fsS "$BASE/catalog/products/p1" | jq .inventory
# Still works: ingress and app sidecars use mTLS automatically.

kubectl -n default run plain-after --restart=Never --rm -i \
  --image=curlimages/curl:8.12.1 \
  --overrides='{"metadata":{"annotations":{"sidecar.istio.io/inject":"false"}}}' \
  --command -- curl -v --max-time 5 http://inventory-service.istio-demo.svc.cluster.local:8080/inventory/p1
# Expected: curl nonzero (reset, empty response or connection failure), not JSON.

CATALOG_POD=$(kubectl -n istio-demo get pod -l app=catalog-service -o jsonpath='{.items[0].metadata.name}')
istioctl proxy-config secret "$CATALOG_POD" -n istio-demo
istioctl proxy-config cluster "$CATALOG_POD" -n istio-demo --fqdn inventory-service.istio-demo.svc.cluster.local -o json | jq '.[].transportSocketMatches'
kubectl -n istio-demo get peerauthentication -o yaml
```

Look for active workload certificate and root CA, TLS socket match and PeerAuthentication STRICT. Combined positive mesh request + negative non-mesh test verifies enforcement; later Prometheus can show mutual_tls. Certificate contents are managed by Istio, not application code. If a temporary Pod remains, delete it with `kubectl -n default delete pod plain-before plain-after --ignore-not-found`. Leave strict enabled for authorization.

### Lesson 9 — authorization policy

Authentication identifies who made the call; authorization decides whether they are allowed. Each app uses its own Kubernetes service account. Allow only authenticated catalog and order identities to GET /inventory/* on workload port 8080. The ingress gateway identity is not in this allow list.

```bash
kubectl apply -f istio/labs/07-inventory-authorization.yaml
sleep 5
curl -fsS "$BASE/catalog/products/p1" | jq .inventory
curl -fsS -H 'Content-Type: application/json' \
  -d '{"customerId":"c1","productId":"p1","quantity":1}' "$BASE/orders" | jq .status
curl -sS -i "$BASE/inventory/p1"
```

Expected: catalog and order continue to receive inventory (200 and 201 respectively); direct gateway → inventory is denied (HTTP 403, often RBAC: access denied). This uses certificate-backed service account principals, not a forgeable caller header. Other services are not selected by this policy. Kubernetes health probes use Istio's default probe rewrite; readiness should stay 2/2.

Reset this policy before running the baseline smoke test again:

```bash
kubectl delete -f istio/labs/07-inventory-authorization.yaml
# Optional: reset to default permissive mode for a clean baseline.
kubectl delete -f istio/labs/06-strict-mtls.yaml
sleep 5
bash scripts/smoke-test.sh
```

### Lesson 10 — observability

Without any add-ons, inspect proxy config, access logs and metrics:

```bash
kubectl -n istio-demo get pods -L app,version
istioctl proxy-status
istioctl analyze -n istio-demo
CATALOG_POD=$(kubectl -n istio-demo get pods -l app=catalog-service -o jsonpath='{.items[0].metadata.name}')
istioctl proxy-config routes "$CATALOG_POD" -n istio-demo
istioctl proxy-config endpoints "$CATALOG_POD" -n istio-demo | grep pricing
kubectl -n istio-demo logs "$CATALOG_POD" -c istio-proxy --tail=30
kubectl -n istio-demo exec "$CATALOG_POD" -c istio-proxy -- pilot-agent request GET stats/prometheus | grep 'istio_requests_total' | head
```

Telemetry in istio/base/40-access-logs.yaml enables Envoy access logs for the app namespace. Observe method/path, status and response flags (UF for upstream connection failure, UO for overflow, UT for upstream timeout, FI for injected fault where applicable). Proxy flags can vary with which proxy logs the error. Read app logs with `kubectl logs ... -c app`. kubelet readiness measures app availability, not full dependency health.

**Optional — Kiali, Prometheus and Grafana (additional infrastructure)**

Install from the exact downloaded Istio distribution; not required for core exercises. These sample add-ons are demo-only and may not include production authentication or persistence.

```bash
ADDONS=.tools/istio-1.32.2/samples/addons
kubectl apply -f "$ADDONS/prometheus.yaml"
kubectl apply -f "$ADDONS/grafana.yaml"
kubectl apply -f "$ADDONS/kiali.yaml"
kubectl -n istio-system rollout status deployment/prometheus --timeout=300s
kubectl -n istio-system rollout status deployment/grafana --timeout=300s
kubectl -n istio-system rollout status deployment/kiali --timeout=300s
```

Generate traffic for at least a minute (repeat order POST occasionally to see payment/shipping/notification edges):

```bash
for i in $(seq 1 60); do
  curl -fsS "$BASE/recommendations/c1" >/dev/null
  curl -fsS -H 'Content-Type: application/json' \
    -d '{"customerId":"c1","productId":"p1","quantity":1}' "$BASE/orders" >/dev/null
  sleep 1
done
```

Open the dashboards in separate terminals (each command opens/forwards a local UI):

```bash
istioctl dashboard kiali
istioctl dashboard prometheus
istioctl dashboard grafana
```

Kiali: select namespace istio-demo, Traffic Graph, Versioned App view and a recent time range (e.g. last 5 minutes). Use canary lab again while generating traffic to see v1/v2 edges. Prometheus: evaluate these PromQL expressions after at least two scrapes:

```promql
sum by (destination_workload, response_code) (
  rate(istio_requests_total{reporter="destination",destination_workload_namespace="istio-demo"}[5m])
)
```

```promql
sum by (destination_version) (
  increase(istio_requests_total{reporter="destination",destination_service_name="pricing-service",destination_workload_namespace="istio-demo"}[5m])
)
```

```promql
sum by (connection_security_policy) (
  rate(istio_requests_total{reporter="destination",destination_workload_namespace="istio-demo"}[5m])
)
```

```promql
histogram_quantile(0.95,
  sum by (le, destination_workload) (
    rate(istio_request_duration_milliseconds_bucket{reporter="destination",destination_workload_namespace="istio-demo"}[5m])
  )
)
```

Expected: request frequency, response code breakdown, pricing version split, mutual_tls for meshed requests and p95 latency in milliseconds. For caller-generated faults/timeouts use reporter="source" because no completed request may reach the destination. Grafana: browse Istio dashboards such as Mesh, Service and Workload to inspect error rates, throughput and latency. Do not expect full distributed tracing from this demo: trace context propagation and a trace collector would be additional work.

References:
- https://istio.io/latest/docs/tasks/traffic-management/
- https://istio.io/latest/docs/tasks/security/authentication/
- https://istio.io/latest/docs/tasks/security/authorization/
- https://istio.io/latest/docs/tasks/observability/kiali/

## 5. Troubleshooting

| Symptom | Check / fix |
|---|---|
| Docker not running or kind create fails | Start Docker Desktop; run docker info; increase Docker memory/CPUs and free disk. |
| JDK wrong or Maven compiler release 21 error | Check java -version, javac -version, mvn -version. Set JAVA_HOME to the Java 21 JDK. |
| Maven dependency download fails | Check internet/proxy, Maven settings and trusted CA; do not disable TLS verification. |
| ErrImagePull, ImagePullBackOff | Run docker images, kind load (scripts/load-images.sh), check exact tags and kind cluster name; ensure both host build and node architecture match. |
| Pod stuck Pending or OOMKilled | kubectl -n istio-demo describe pod POD; increase Docker memory/CPU; inspect previous logs. |
| 1/1 instead of 2/2 | kubectl get ns istio-demo --show-labels; verify istiod exists and injection label is enabled; kubectl -n istio-demo rollout restart deployment; wait for 2/2. |
| App crashes or not Ready | kubectl -n istio-demo logs POD -c app; describe Pod; verify actuator port 8080 and readiness; allow startup time. |
| Gateway external IP Pending | Normal on kind. Use kubectl -n istio-system port-forward svc/istio-ingressgateway 8088:80. |
| Gateway 404 | Check BASE, path, Gateway selector, ingress VirtualService and namespace. No route exposes /actuator or /prices. |
| Gateway 503 | kubectl -n istio-demo get endpointslices; check Ready Pods, proxy-status, VirtualService, DestinationRule and fault/circuit-breaker policies. |
| Canary only v1 | Verify pricing v2 Ready and labels version=v2 and pricing-routing weights; await propagation, sample 100+ requests. |
| 504 in normal path | Check pricing route; reset to stable; investigate upstream app/proxy logs. |
| Retry path returns 503 | Verify timeout-retry lab is applied and v1 Ready; check flaky endpoint and proxy routes; rerun with fresh request. |
| Auth returns 403 | Check selectors and service accounts; direct gateway inventory is intentionally denied after policy application. Keep strict mTLS enabled for principal checks. |
| Plaintext still works | Confirm strict PeerAuthentication namespace and that the test Pod has only one container, no injection. |
| Kiali blank graph or Grafana no data | Ensure add-on Pods Ready, Prometheus target up; generate traffic for 1–2 minutes and choose a recent time interval. |
| Port 8088 in use | Port-forward 18088:80 instead and export BASE=http://127.0.0.1:18088; use BASE_URL="$BASE" bash scripts/smoke-test.sh. |

Useful SRE commands:

```bash
kubectl -n istio-demo get events --sort-by=.lastTimestamp
kubectl -n istio-demo get endpointslices
kubectl -n istio-demo describe deployment catalog-service-v1
kubectl -n istio-demo logs deployment/catalog-service-v1 -c app --tail=60
kubectl -n istio-demo logs deployment/catalog-service-v1 -c istio-proxy --tail=60
istioctl analyze -n istio-demo
istioctl proxy-status
```

## 6. Clean up

Stop all kubectl/istioctl port-forwards and dashboard commands with Ctrl+C. Confirm you are targeting the lab:

```bash
kubectl config current-context
# Must be kind-istio-demo.
kind delete cluster --name istio-demo
```

Deleting the named kind cluster removes the application, Istio and optional add-ons together. Optional removal of the local demo image tags (does not delete unrelated images):

```bash
for service in customer catalog pricing inventory cart order payment shipping notification recommendation; do
  docker image rm "istio-demo/${service}-service:v1"
done
docker image rm istio-demo/pricing-service:v2
```

No need to prune unrelated Docker images or volumes.
