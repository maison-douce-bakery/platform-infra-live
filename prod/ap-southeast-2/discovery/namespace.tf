# A private Route 53 zone attached to the VPC, managed by Cloud Map: ECS publishes the IP of each registered task here.
resource "aws_service_discovery_private_dns_namespace" "this" {
  name        = local.namespace_name
  description = "Private DNS names of the platform services"
  vpc         = data.aws_vpc.this.id
}
