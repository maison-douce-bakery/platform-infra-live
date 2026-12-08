locals {
  name              = "mdb-prod-data-apps"
  capacity_provider = "FARGATE"

  marmot_image       = "452258152479.dkr.ecr.ap-southeast-2.amazonaws.com/mdb/marmot@sha256:c0f96c4fd54ddbe8a12f1948414782eda4ea46de1ffdb46e11fb7db8a7fd92b2"
  cube_image         = "452258152479.dkr.ecr.ap-southeast-2.amazonaws.com/mdb/cube@sha256:4d879edaf1ce6fc832fed03c7b43dfa83329a68382b4d52f9e373b40359aee4f"
  cube_mcp_image     = "452258152479.dkr.ecr.ap-southeast-2.amazonaws.com/mdb/cube-mcp@sha256:0548429da7ac2940d469411daf581076a88fa82c3f58065275db8c030bf1f30f"
  dbhub_image        = "452258152479.dkr.ecr.ap-southeast-2.amazonaws.com/mdb/dbhub@sha256:8ad7b28cde6c45654e532edcfd484ddc3952b6569eb36776a96177dc90ffd281"
  agent_image        = "452258152479.dkr.ecr.ap-southeast-2.amazonaws.com/mdb/bakery-agent@sha256:feef01daf301c04e8bc8aa9bd4ddd914326c59a1e2e83276e0c3da678b13b979"
  assistant_ui_image = "452258152479.dkr.ecr.ap-southeast-2.amazonaws.com/mdb/assistant-ui@sha256:21253531f9aacfe0eb8a472c9521d142806313975d69b4179db2b75fab1c918e"

  # The containers share one network namespace, so they reach each other on the loopback address.
  # Marmot keeps 8080 (its load balancer target group), so DBHub moves to 8081.
  cube_port     = 4000
  cube_mcp_port = 8001
  dbhub_port    = 8081
  agent_port    = 8123
  ui_port       = 3000

  # Seconds a container waits for the ones it starts after (Cube takes about a minute to be ready on this task).
  start_timeout = 300

  agent_model            = "gpt-6-luna"
  agent_reasoning_effort = "medium"

  ssm_account = "arn:aws:ssm:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:parameter"

  # Created by hand with the CLI, never read by Terraform. The role cube_ro comes from the data-platform stack.
  marmot_db_password_arn    = "${local.ssm_account}/mdb/prod/marmot/db-password"
  marmot_encryption_key_arn = "${local.ssm_account}/mdb/prod/marmot/encryption-key"
  cube_db_password_arn      = "${local.ssm_account}/mdb/prod/cube/db-password"
  cube_api_secret_arn       = "${local.ssm_account}/mdb/prod/cube/api-secret"
  dbhub_dsn_arn             = "${local.ssm_account}/mdb/prod/dbhub/postgres-dsn"
  openai_api_key_arn        = "${local.ssm_account}/mdb/prod/agent/openai-api-key"
  marmot_api_key_arn        = "${local.ssm_account}/mdb/prod/agent/marmot-api-key"
}
