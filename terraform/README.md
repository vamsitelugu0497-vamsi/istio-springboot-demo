# Terraform — EKS + Istio for istio-springboot-demo

This is an alternative to the earlier eksctl deployment path. **Use Terraform or eksctl, not both for the same cluster.** If you have already created an EKS cluster named istio-springboot-demo using eksctl, do not run this Terraform apply over it. Clean it up using its original deployment method first, or intentionally design a separate cluster/name. Terraform cannot automatically adopt existing resources.

The two Terraform roots use separate local states:

1. `terraform/eks` provisions a new VPC, public subnets, internet gateway, routing, IAM, EKS, launch template and managed worker node group.
2. `terraform/istio` reads the EKS cluster and installs Istio base CRDs, istiod, the ingress gateway with Helm, and labels the application namespace for automatic sidecar injection.

The separate roots are intentional: Helm needs a reachable Kubernetes API, and Istio must be destroyed while that API still exists.

## Architecture and defaults

| Component | Setting |
|---|---|
| Region / cluster | us-east-1 / istio-springboot-demo |
| Kubernetes | 1.36 (standard support) |
| Worker group | 2 x m6i.large, On-Demand, AL2023 x86_64 |
| VPC | 10.40.0.0/16, two /24 public subnets in separate supported AZs |
| Node storage | 20 GiB gp3 encrypted per node |
| API endpoint | Private endpoint for nodes, public endpoint restricted to your public IPv4 /32 |
| Istio | 1.32.2, sidecars, official Helm repository |
| Ingress | ClusterIP (port-forward only; no cloud load balancer) |
| Namespace | istio-demo, istio-injection=enabled |
| Terraform | 1.14.3 tested CLI syntax; >=1.14.3, <2.0.0 |
| Providers | AWS 6.75.0, Helm 3.3.0, Kubernetes 3.6.0 |

No databases, NAT Gateway or public load balancer. The root application code and original Istio lab manifests remain unchanged. The optional app scripts publish to ECR and deploy the same ten services with eleven deployments (pricing v1 and v2).

This is a paid learning project, not a production architecture. Approximate base on-demand cost is $0.302/hour ($7.25/day) for the EKS standard-support fee, two EC2 workers and their public IPv4 addresses, excluding storage, ECR, network traffic, taxes and other charges. Check the AWS pricing calculator and your account before deploying. Cleanup is required even when your laptop is off. Public node subnets, node-role CNI permissions, creator admin access and local-only HTTP are learning trade-offs. For production use private nodes, dedicated workload IAM identities, explicitly managed add-ons, TLS, authentication, controlled egress and a supported Spring Boot version. Spring Boot 3.5.16 in the original application is outside open-source maintenance.

## Step 1 — Install tools and authenticate (MacBook M2)

After extracting the ZIP into the existing project, run commands from the repository root.

```bash
cd ~/Downloads/istio-springboot-demo
brew tap hashicorp/tap
brew install hashicorp/tap/terraform
brew install awscli kubectl jq
terraform version
aws --version
kubectl version --client
aws sts get-caller-identity
aws eks list-clusters --region us-east-1
```

Use kubectl within one minor of Kubernetes 1.36. Install AWS CLI v2 and use an appropriately authorized AWS learning account/role. For IAM Identity Center, run `aws configure sso` and `aws sso login --profile YOUR_PROFILE`, then set `AWS_PROFILE` accordingly. Use the same identity for Terraform and kubectl. Permissions to create IAM, EKS, EC2/VPC, launch templates, and service-linked roles are needed; publishing apps requires ECR permissions. Do not share or commit keys, tokens, kubeconfig, state files or plan files. Ensure sufficient on-demand Standard vCPU quota (at least four).

To deploy Spring Boot after the infrastructure, ensure Docker Desktop, Maven, Java 21 and Istio CLI 1.32.2 are available:

```bash
brew install maven
# Install Java 21 if missing:
brew install --cask temurin@21
export JAVA_HOME=$(/usr/libexec/java_home -v 21)
export PATH="$JAVA_HOME/bin:$PATH"
mkdir -p .tools
# Skip installation if the same Istio distribution already exists.
(cd .tools && curl -fsSL https://istio.io/downloadIstio | ISTIO_VERSION=1.32.2 sh -)
export PATH="$PWD/.tools/istio-1.32.2/bin:$PATH"
docker info
mvn -version
istioctl version --remote=false
```

Optional (recommended before provisioning the paid cluster): publish the images first. This requires ECR charges, but avoids paying for idle EKS while building.

```bash
export RELEASE_TAG=demo-1
bash terraform/scripts/publish-images.sh
```

The script builds Linux AMD64 images (even on your ARM64 Mac), runs Maven tests, creates ten tagged ECR repositories and pushes eleven image tags. It does not create a cluster.

## Step 2 — Create AWS resources with Terraform

```bash
# Restrict public Kubernetes API access to your current IPv4 address.
export TF_VAR_admin_cidr="$(curl -4 -fsS https://checkip.amazonaws.com)/32"
echo "$TF_VAR_admin_cidr"

terraform -chdir=terraform/eks init
terraform -chdir=terraform/eks validate
terraform -chdir=terraform/eks plan -out=eks.tfplan
terraform -chdir=terraform/eks apply eks.tfplan
```

Check the plan before applying. This command starts AWS billing. Provisioning often takes tens of minutes. The Terraform configuration tags the created cluster, excludes the unsupported EKS availability zone ID use1-az3, and uses an encrypted launch template with IMDSv2-required metadata access. Terraform intentionally uses the EKS default self-managed VPC CNI, CoreDNS and kube-proxy add-ons in this lab.

You can also copy `terraform/eks/terraform.tfvars.example` to `terraform/eks/terraform.tfvars` and replace the example address with your actual /32 instead of the environment variable. Never use an unrestricted endpoint CIDR. If your public IP changes later, update this input and rerun plan/apply for the EKS root, then use kubectl again.

Configure local kubectl access:

```bash
aws eks update-kubeconfig --region us-east-1 --name istio-springboot-demo --alias istio-springboot-demo-eks
kubectl config use-context istio-springboot-demo-eks
kubectl get nodes -o wide
kubectl -n kube-system get pods
```

Expected: two Ready EC2 workers and running core Kubernetes components.

## Step 3 — Install Istio with Terraform

```bash
terraform -chdir=terraform/istio init
terraform -chdir=terraform/istio validate
terraform -chdir=terraform/istio plan -out=istio.tfplan
terraform -chdir=terraform/istio apply istio.tfplan
```

Terraform uses the AWS provider to find the cluster, fresh AWS CLI EKS authentication tokens, and the Helm provider to install the three pinned Istio charts in dependency order. It creates namespace istio-demo with the injection label. You do not need to execute istioctl install or the earlier eks/deploy.sh (which also installs Istio). Mixing Helm and istioctl installation ownership is not supported by this guide.

```bash
kubectl -n istio-system get deployments,pods,services
kubectl get namespace istio-demo --show-labels
kubectl -n istio-system get svc istio-ingressgateway
```

Expected: istiod and istio-ingressgateway ready, gateway type ClusterIP, namespace label istio-injection=enabled.

## Step 4 — Optional: deploy the existing Spring Boot app

If you skipped the earlier publishing step, run it now. Keep the same release tag for publishing and deploying.

```bash
export RELEASE_TAG=demo-1
bash terraform/scripts/publish-images.sh
bash terraform/scripts/deploy-app.sh
bash terraform/scripts/verify.sh
```

No additional Spring Boot service is introduced. The deployment script checks the Terraform cluster tags and kubeconfig endpoint, verifies that Istio is already installed, and rewrites the existing workload image URIs to point to your account's ECR registry. Existing Kubernetes manifests preserve their names, selectors, ports, and readiness probes. Expected: 10 application Services and 11 application Pods with 2/2 containers Ready.

Open a second terminal and keep this running:

```bash
kubectl -n istio-system port-forward svc/istio-ingressgateway 8088:80
```

In your original terminal:

```bash
export BASE=http://127.0.0.1:8088
curl -fsS "$BASE/customers/c1" | jq
curl -fsS "$BASE/catalog/products/p1" | jq
bash scripts/smoke-test.sh
```

Read the repository-root README lessons 4–10 for canary deployment, promotion, retry and timeout, circuit breaking, fault injection, strict mutual TLS, authorization and optional Kiali, Prometheus and Grafana. Apply policies sequentially and restore the baseline between lessons. For example:

```bash
kubectl apply -f istio/labs/01-canary.yaml
sleep 5
for i in $(seq 1 100); do
  curl -fsS "$BASE/catalog/products/p1" | jq -r .price.version
done | sort | uniq -c
kubectl apply -f istio/base/30-pricing-stable.yaml
```

Expect roughly 80% v1 and 20% v2 (not exact). To release a new application build, change RELEASE_TAG to a new, unique value and publish/deploy again.

## Step 5 — Cleanup

Destroy in the reverse order: applications + Istio first, then EKS and VPC. Stop port-forward and dashboard sessions. Delete any cloud LoadBalancer Services or persistent volumes you independently created and confirm their external AWS resources are gone **before** destroying the cluster. The Terraform-managed Istio gateway is ClusterIP, not a cloud load balancer.

```bash
terraform -chdir=terraform/istio destroy
terraform -chdir=terraform/eks destroy
```

The first destroy also deletes the Terraform-managed istio-demo namespace, its in-memory application workloads and any lab manifests; the EKS root deletes only the infrastructure in its dedicated state. Save anything needed before destruction. Use the same state files and AWS identity/region. Do not remove state files until destruction is confirmed. ECR repositories are outside Terraform state in this design and are retained by default; optionally remove them permanently with:

```bash
bash terraform/scripts/delete-images.sh
```

This script verifies project tags and requires typing DELETE-ECR. Verify all unwanted AWS resources are gone in Billing, EC2, VPC, EKS and ECR:

```bash
aws eks list-clusters --region us-east-1
aws ecr describe-repositories --region us-east-1 --query "repositories[?starts_with(repositoryName, 'istio-springboot-demo/')].repositoryName"
```

## Troubleshooting

- **Terraform provider init errors:** use Terraform >=1.14.3, Internet access and supported native ARM64 binaries; retry `terraform init` on the Mac. The version locks use signed provider checksums. Run `terraform validate` for both roots.
- **Unauthorized:** verify the actual AWS role with `aws sts get-caller-identity`, refresh SSO and confirm it is the cluster creator or otherwise has a suitable EKS access entry.
- **API timeout:** refresh your public /32 in the EKS Terraform input and apply the change from the EKS root.
- **Node creation failure:** inspect the managed node group's health in AWS, available EC2 capacity, service quotas, IAM attachments and route table. Do not create an unmanaged replacement cluster.
- **Istio Helm error:** check EKS nodes and core pods for readiness first; check `kubectl get events -A`. Review Helm release state and run Terraform plan before trying again.
- **ImagePullBackOff:** inspect Pod events, ECR tags, node role permissions and network. An exec-format error usually means the image was built with the wrong CPU architecture; publish AMD64 under a new immutable tag.
- **No sidecar:** check `istio-injection=enabled` label and Istio webhook readiness. Restart existing workloads if they were created before injection.

Keep .terraform.lock.hcl in Git. Keep .tfstate, .terraform, tfplans and local variable files private (the included .gitignore excludes them). This project uses local state for simplicity; a real team should use a secured remote state backend and review plans through CI/CD.

## References

- https://docs.aws.amazon.com/eks/latest/userguide/network-reqs.html
- https://docs.aws.amazon.com/eks/latest/userguide/kubernetes-versions.html
- https://docs.aws.amazon.com/eks/latest/userguide/create-node-role.html
- https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_cluster
- https://registry.terraform.io/providers/hashicorp/helm/latest/docs
- https://istio.io/latest/docs/setup/install/helm/
- https://istio.io/latest/docs/releases/supported-releases/
- https://aws.amazon.com/eks/pricing/
