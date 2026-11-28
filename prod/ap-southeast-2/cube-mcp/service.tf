module "service" {
  source = "git::https://github.com/maison-douce-bakery/platform-terraform-modules.git//modules/ecs-service?ref=ecs-service/v0.7.0"

  name                   = local.name
  cluster_name           = data.aws_ecs_cluster.this.cluster_name
  capacity_provider_name = local.capacity_provider
  vpc_id                 = data.aws_vpc.this.id
  subnet_ids             = data.aws_subnets.public.ids

  # No NAT: the task gets a public IPv4 to pull its image. Nothing is allowed in: the MCP server has no callers yet.
  assign_public_ip = true

  image = local.cube_mcp_image

  # ECS Exec stays on for SSM port forwarding and shell access.
  container_port         = 8001
  enable_execute_command = true

  cpu    = 256
  memory = 512

  environment = {
    CUBE_API_URL = local.cube_api_url
  }

  ssm_secrets = {
    CUBEJS_API_SECRET = local.api_secret_arn
  }

  desired_count = 1

  permissions_boundary_arn = data.aws_iam_policy.boundary.arn
}

# Lets the MCP server call Cube. Can't be in the module's `depends_on`: it needs the module's
# security group, which would be a cycle.
resource "aws_vpc_security_group_ingress_rule" "cube_from_service" {
  security_group_id            = data.aws_security_group.cube.id
  referenced_security_group_id = module.service.security_group_id
  ip_protocol                  = "tcp"
  from_port                    = local.cube_port
  to_port                      = local.cube_port
  description                  = local.name
}
