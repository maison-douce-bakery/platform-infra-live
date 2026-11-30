module "service" {
  source = "git::https://github.com/maison-douce-bakery/platform-terraform-modules.git//modules/ecs-service?ref=ecs-service/v0.9.0"

  name                   = local.name
  cluster_name           = data.aws_ecs_cluster.this.cluster_name
  capacity_provider_name = local.capacity_provider
  vpc_id                 = data.aws_vpc.this.id
  subnet_ids             = data.aws_subnets.public.ids

  # No NAT: the task gets a public IPv4 to pull its images and to reach the OpenAI API. Inbound is only the edge stack's ALB,
  # on the ports of Marmot and the UI (the UI is public behind a Cognito sign-in; Marmot has its own login).
  # ECS Exec stays on for SSM port forwarding and shell access; pass --container to pick one.
  assign_public_ip       = true
  enable_execute_command = true

  # Marmot is the main container.
  container_name = "marmot"
  image          = local.marmot_image
  container_port = 8080

  target_group_arn                  = data.aws_lb_target_group.marmot.arn
  ingress_security_group_ids        = [data.aws_security_group.edge_alb.id]
  health_check_grace_period_seconds = 300

  # One small task for the interactive services; the load is light and slow answers are fine.
  cpu    = 512
  memory = 2048

  environment = {
    MARMOT_DATABASE_HOST     = data.aws_db_instance.this.address
    MARMOT_DATABASE_PORT     = tostring(data.aws_db_instance.this.port)
    MARMOT_DATABASE_NAME     = "marmot"
    MARMOT_DATABASE_USER     = "marmot"
    MARMOT_DATABASE_SSLMODE  = "require"
    MARMOT_TELEMETRY_ENABLED = "false"
  }

  ssm_secrets = {
    MARMOT_DATABASE_PASSWORD     = local.marmot_db_password_arn
    MARMOT_SERVER_ENCRYPTION_KEY = local.marmot_encryption_key_arn
  }

  # The containers start in order, one step at a time: the task is small and starting all of them at once starves Cube,
  # while DBHub exits at once if Cube's SQL port is not open yet. Cube -> DBHub and the MCP server -> the agent -> the UI.
  additional_containers = {
    cube = {
      image = local.cube_image
      port  = local.cube_port

      # /readyz needs no token. Node is in the image.
      health_check = {
        command      = ["CMD-SHELL", "node -e \"require('http').get('http://127.0.0.1:${local.cube_port}/readyz', r => process.exit(r.statusCode === 200 ? 0 : 1)).on('error', () => process.exit(1))\""]
        interval     = 15
        timeout      = 5
        retries      = 5
        start_period = 180
      }

      environment = {
        CUBEJS_DB_TYPE = "postgres"
        CUBEJS_DB_HOST = data.aws_db_instance.this.address
        CUBEJS_DB_PORT = tostring(data.aws_db_instance.this.port)
        CUBEJS_DB_NAME = "bakery"
        CUBEJS_DB_USER = "cube_ro"
        # RDS requires TLS; like sslmode=require elsewhere, Cube does not verify the certificate by default.
        CUBEJS_DB_SSL = "true"
        # Production mode: the API requires a JWT signed with CUBEJS_API_SECRET.
        CUBEJS_DEV_MODE = "false"
        # No Cube Store yet: the default in production is the Cube Store driver.
        CUBEJS_CACHE_AND_QUEUE_DRIVER = "memory"
        CUBEJS_TELEMETRY              = "false"
        # The SQL API (PostgreSQL protocol) is what DBHub connects to.
        CUBEJS_PG_SQL_PORT = "15432"
        CUBEJS_SQL_USER    = "cube"
      }

      ssm_secrets = {
        CUBEJS_DB_PASS      = local.cube_db_password_arn
        CUBEJS_API_SECRET   = local.cube_api_secret_arn
        CUBEJS_SQL_PASSWORD = local.cube_sql_password_arn
      }
    }

    cube-mcp = {
      image = local.cube_mcp_image
      port  = local.cube_mcp_port

      depends_on    = { cube = "HEALTHY" }
      start_timeout = local.start_timeout

      environment = {
        CUBE_API_URL = "http://127.0.0.1:${local.cube_port}/cubejs-api/v1"
      }

      # The same secret signs the JWTs Cube accepts.
      ssm_secrets = {
        CUBEJS_API_SECRET = local.cube_api_secret_arn
      }
    }

    dbhub = {
      image = local.dbhub_image
      port  = local.dbhub_port

      depends_on    = { cube = "HEALTHY" }
      start_timeout = local.start_timeout

      # The image listens on 8080, which Marmot uses.
      command = ["--transport", "http", "--port", tostring(local.dbhub_port), "--config", "/etc/dbhub/dbhub.toml"]

      environment = {
        # The Host headers DBHub accepts: the tunnel and the loopback address.
        DBHUB_ALLOWED_HOSTS = "localhost,127.0.0.1"
      }

      # The connection string holds the password of Cube's SQL user and points to 127.0.0.1:15432.
      ssm_secrets = {
        DBHUB_CUBE_DSN = local.dbhub_cube_dsn_arn
      }
    }

    bakery-agent = {
      image = local.agent_image
      port  = local.agent_port

      depends_on    = { cube-mcp = "START", dbhub = "START" }
      start_timeout = local.start_timeout

      environment = {
        CUBE_MCP_URL                  = "http://127.0.0.1:${local.cube_mcp_port}/mcp"
        DBHUB_MCP_URL                 = "http://127.0.0.1:${local.dbhub_port}/mcp"
        MARMOT_MCP_URL                = "http://127.0.0.1:8080/api/v1/mcp"
        BAKERY_AGENT_MODEL            = local.agent_model
        BAKERY_AGENT_REASONING_EFFORT = local.agent_reasoning_effort
        # The MCP servers start with the agent in the same task, and Cube starts slowly on a small task: keep trying for 3 minutes.
        MCP_DISCOVERY_ATTEMPTS = "90"
      }

      ssm_secrets = {
        OPENAI_API_KEY = local.openai_api_key_arn
        MARMOT_API_KEY = local.marmot_api_key_arn
      }
    }

    assistant-ui = {
      image = local.assistant_ui_image
      port  = local.ui_port

      depends_on    = { bakery-agent = "START" }
      start_timeout = local.start_timeout

      target_group_arn = data.aws_lb_target_group.ui.arn

      environment = {
        BAKERY_AGENT_URL = "http://127.0.0.1:${local.agent_port}/agent"
      }
    }
  }

  desired_count = 1

  # One task at a time: stop the old task before starting the new one.
  deployment_minimum_healthy_percent = 0
  deployment_maximum_percent         = 100

  permissions_boundary_arn = data.aws_iam_policy.boundary.arn
}

# Lets Marmot and Cube connect to RDS (as marmot and cube_ro). Can't be in the module's `depends_on`: it needs
# the module's security group, which would be a cycle.
resource "aws_vpc_security_group_ingress_rule" "rds_from_service" {
  security_group_id            = data.aws_security_group.rds.id
  referenced_security_group_id = module.service.security_group_id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  description                  = local.name
}
