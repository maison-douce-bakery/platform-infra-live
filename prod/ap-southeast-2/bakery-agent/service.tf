module "service" {
  source = "git::https://github.com/maison-douce-bakery/platform-terraform-modules.git//modules/ecs-service?ref=ecs-service/v0.7.2"

  name                   = local.name
  cluster_name           = data.aws_ecs_cluster.this.cluster_name
  capacity_provider_name = local.capacity_provider
  vpc_id                 = data.aws_vpc.this.id
  subnet_ids             = data.aws_subnets.public.ids

  # No NAT: the task gets a public IPv4 to pull its image and to reach the OpenAI API. Nothing is allowed in yet: the UI will be.
  assign_public_ip = true

  image = local.agent_image

  # ECS Exec stays on for SSM port forwarding and shell access.
  container_port         = 8123
  enable_execute_command = true

  # Callers find the agent as bakery-agent.mdb.internal.
  service_discovery = {
    namespace_id = data.aws_service_discovery_dns_namespace.this.id
    name         = "bakery-agent"
  }

  cpu    = 512
  memory = 1024

  environment = {
    CUBE_MCP_URL                  = local.cube_mcp_url
    DBHUB_MCP_URL                 = local.dbhub_mcp_url
    BAKERY_AGENT_MODEL            = local.agent_model
    BAKERY_AGENT_REASONING_EFFORT = local.agent_reasoning_effort
  }

  ssm_secrets = {
    OPENAI_API_KEY = local.openai_api_key_arn
  }

  desired_count = 1

  permissions_boundary_arn = data.aws_iam_policy.boundary.arn
}

# Lets the agent call the Cube MCP server. Can't be in the module's `depends_on`: it needs the module's
# security group, which would be a cycle.
resource "aws_vpc_security_group_ingress_rule" "cube_mcp_from_service" {
  security_group_id            = data.aws_security_group.cube_mcp.id
  referenced_security_group_id = module.service.security_group_id
  ip_protocol                  = "tcp"
  from_port                    = local.cube_mcp_port
  to_port                      = local.cube_mcp_port
  description                  = local.name
}

# Lets the agent call DBHub.
resource "aws_vpc_security_group_ingress_rule" "dbhub_from_service" {
  security_group_id            = data.aws_security_group.dbhub.id
  referenced_security_group_id = module.service.security_group_id
  ip_protocol                  = "tcp"
  from_port                    = local.dbhub_port
  to_port                      = local.dbhub_port
  description                  = local.name
}
