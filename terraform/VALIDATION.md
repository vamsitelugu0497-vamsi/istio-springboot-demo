# Validation results (2026-12-26)

- Terraform CLI 1.14.3 `terraform fmt -recursive -check` passed; the HCL parsed successfully.
- `terraform init -backend=false` succeeded for both roots. AWS 6.75.0, Helm 3.3.0 and Kubernetes 3.6.0 were downloaded and verified as signed providers, and dependency locks were generated.
- `terraform validate` was attempted for both roots but could not load provider schemas: the execution sandbox denied provider local Unix socket creation (operation not permitted). The actual provider validation result is therefore **unverified**, not passed. Run validate and inspect both plans on your Mac before applying.
- Helm CLI 3.19.0 downloaded the official Istio 1.32.2 base, istiod and gateway charts and rendered all three with the supplied values.
- Rendered gateway Service was named istio-ingressgateway, in istio-system, type ClusterIP; its selector and Deployment matched istio=ingressgateway, with HTTP port 80. No LoadBalancer was generated.
- Istio 1.32.2 offline analyzer found no issues in the Helm output plus the original namespace, ECR-rendered workloads and base policies. Each of the seven lab variants passed offline analysis too; authorization was analyzed with strict mTLS.
- All optional Bash scripts passed `bash -n`. ECR rendering produced eleven correct image references, ten unchanged application Services, and unchanged workload metadata, ports, probes, and selectors.
- AWS provisioning, AWS authentication, a live EKS endpoint, Terraform plan/apply/destroy, image builds and pushes, kubelet image pulls and actual HTTP responses were not executed in this environment. Your AWS account, quotas, permissions, and live deployment must be verified on your Mac. No AWS resources were created and no charge was incurred by this validation.
