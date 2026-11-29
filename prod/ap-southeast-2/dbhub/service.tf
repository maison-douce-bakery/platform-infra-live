module "service" {
  source = "git::https://github.com/maison-douce-bakery/platform-terraform-modules.git//modules/ecs-service?ref=ecs-service/v0.7.2"

  name                   = local.name
  cluster_name           = data.aws_ecs_cluster.this.cluster_name
  capacity_provider_name = local.capacity_provider
  vpc_id                 = data.aws_vpc.this.id
  subnet_ids             = data.aws_subnets.public.ids

  # No NAT: the task gets a public IPv4 to pull its image. Only the agent is allowed in, through its own security group rule.
  assign_public_ip = true

  image = local.dbhub_image

  # ECS Exec stays on for SSM port forwarding and shell access.
  container_port         = 8080
  enable_execute_command = true

  # Callers find DBHub as dbhub.mdb.internal.
  service_discovery = {
    namespace_id = data.aws_service_discovery_dns_namespace.this.id
    name         = "dbhub"
  }

  cpu    = 256
  memory = 512

  environment = {
    # The Host headers DBHub accepts: the tunnel and the Cloud Map name.
    DBHUB_ALLOWED_HOSTS = "localhost,127.0.0.1,dbhub.mdb.internal"
  }

  ssm_secrets = {
    DBHUB_CUBE_DSN = local.cube_dsn_arn
  }

  desired_count = 1

  permissions_boundary_arn = data.aws_iam_policy.boundary.arn
}

# Lets DBHub reach Cube's SQL API. Can't be in the module's `depends_on`: it needs the module's
# security group, which would be a cycle.
resource "aws_vpc_security_group_ingress_rule" "cube_from_service" {
  security_group_id            = data.aws_security_group.cube.id
  referenced_security_group_id = module.service.security_group_id
  ip_protocol                  = "tcp"
  from_port                    = local.cube_sql_port
  to_port                      = local.cube_sql_port
  description                  = local.name
}
