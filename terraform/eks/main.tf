resource "aws_eks_cluster" "lab" {
  name     = local.cluster_name
  version  = local.kubernetes_version
  role_arn = aws_iam_role.cluster.arn

  # The EKS API installs the default VPC CNI, CoreDNS and kube-proxy add-ons.
  bootstrap_self_managed_addons = true

  # Cluster creator is the initial Kubernetes admin for the learning lab.
  access_config {
    authentication_mode                         = "API_AND_CONFIG_MAP"
    bootstrap_cluster_creator_admin_permissions = true
  }

  # Avoid extended-support pricing; EKS may auto-upgrade when standard support ends.
  upgrade_policy {
    support_type = "STANDARD"
  }

  vpc_config {
    subnet_ids              = aws_subnet.public[*].id
    endpoint_private_access = true
    endpoint_public_access  = true
    public_access_cidrs     = [var.admin_cidr]
  }

  depends_on = [
    aws_iam_role_policy_attachment.cluster,
    aws_route.internet,
    aws_route_table_association.public
  ]
}

# EKS selects the latest compatible AL2023 optimized AMI.
# Launch template provides encrypted gp3 storage and disables IMDSv1.
# Do not set AMI ID, key pair, subnet or instance type here.
resource "aws_launch_template" "node" {
  name_prefix = "${local.cluster_name}-tf-"

  block_device_mappings {
    device_name = "/dev/xvda"

    ebs {
      volume_size           = 20
      volume_type           = "gp3"
      encrypted             = true
      delete_on_termination = true
    }
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name    = "${local.cluster_name}-worker"
      Project = local.cluster_name
    }
  }

  tag_specifications {
    resource_type = "volume"
    tags          = { Project = local.cluster_name }
  }
}

resource "aws_eks_node_group" "lab" {
  cluster_name    = aws_eks_cluster.lab.name
  node_group_name = "istio-demo-workers"
  node_role_arn   = aws_iam_role.node.arn
  subnet_ids      = aws_subnet.public[*].id
  version         = aws_eks_cluster.lab.version
  ami_type        = "AL2023_x86_64_STANDARD"
  capacity_type   = "ON_DEMAND"
  instance_types  = ["m6i.large"]

  scaling_config {
    desired_size = 2
    min_size     = 2
    max_size     = 2
  }

  update_config {
    max_unavailable = 1
  }

  launch_template {
    id      = aws_launch_template.node.id
    version = tostring(aws_launch_template.node.latest_version)
  }

  labels = {
    workload = "istio-demo"
  }

  depends_on = [aws_iam_role_policy_attachment.node]
}
