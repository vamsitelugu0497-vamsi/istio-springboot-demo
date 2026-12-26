output "cluster_name" {
  value = aws_eks_cluster.lab.name
}

output "region" {
  value = local.region
}

output "cluster_endpoint" {
  value = aws_eks_cluster.lab.endpoint
}

output "vpc_id" {
  value = aws_vpc.lab.id
}

output "node_group_name" {
  value = aws_eks_node_group.lab.node_group_name
}

output "kubeconfig_command" {
  value = "aws eks update-kubeconfig --region ${local.region} --name ${aws_eks_cluster.lab.name} --alias istio-springboot-demo-eks"
}
