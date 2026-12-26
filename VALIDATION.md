# Validation report

Validated 2026-12-26 using Temurin Java 21.0.13.1+2, Maven 3.9.16, Spring Boot 3.5.16 and Istio CLI 1.32.2.

| Check | Result |
|---|---|
| Maven reactor compilation, tests and packaging | BUILD SUCCESS for parent plus all 10 modules |
| Final tests (including rechecking customer and catalog after adding endpoint/flow tests) | 22 passed; 0 failed, 0 errors, 0 skipped |
| Executable Spring Boot jars | 10 app.jar archives inspected; each contains application.yml and Spring Boot 3.5.16 |
| Project consistency | 10 matching Maven modules, Kubernetes Services and service accounts; 11 deployments; matching labels, ports, image tags, route destinations, subsets and authorization principals |
| Istio manifest schema checks | istioctl validate accepted all 11 Istio YAML files |
| Kubernetes workload schema check | istioctl validate accepted k8s/10-services.yaml |
| Baseline offline Istio analysis | No validation issues using generated 1.32.2 demo control-plane manifests |
| Seven separate lab configurations | No validation issues for each variant; authorization analyzed with strict mTLS |
| Shell scripts | bash -n passed for all four scripts |
| Temurin runtime tag | Docker Hub metadata confirms 21.0.13.1_2-jre for Linux arm64 and amd64 |

The unit/MockMvc tests cover every readiness endpoint; sample service behavior; v2 discount; the transient pricing failure; and the catalog, order and recommendation call sequences using controlled in-process dependencies. These tests do not replace a live service mesh integration test. The initial workspace-only Maven proxy/trust setup and JVM attach limitation were resolved for compilation/testing; no TLS verification bypass or machine-specific proxy configuration is included.

The execution workspace did **not** have a usable Docker daemon or kind cluster, so the Docker builds, kind installation, deployed Envoy injection, live traffic distributions, circuit breaker, strict mTLS, authorization and dashboards were **not** executed. The README contains runnable commands and representative expected results for those tests. The included smoke-test script is intended to be run after deploying to your own kind cluster.

Generated jars, Maven caches, CLI downloads and rendered Istio control-plane manifests are excluded from the source archive. Running scripts/build-images.sh creates the jars/images locally.
