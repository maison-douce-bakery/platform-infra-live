locals {
  name              = "mdb-prod-data-apps"
  capacity_provider = "FARGATE"

  marmot_image       = "452258152479.dkr.ecr.ap-southeast-2.amazonaws.com/mdb/marmot@sha256:5bfa79ed4dee9d4218d7494a87cd59aab5f00fc1bf37c0534806a0762e18bc7f"
  cube_image         = "452258152479.dkr.ecr.ap-southeast-2.amazonaws.com/mdb/cube@sha256:36152ee74e2799a7715768a9a783ced0c05f6062cc1a3a73bd741666e5f31fec"
  cube_mcp_image     = "452258152479.dkr.ecr.ap-southeast-2.amazonaws.com/mdb/cube-mcp@sha256:e57cf9499f9ce7566b364ce1d5d7882a7edbc5a3ae864dc2050a0552cfd28a07"
  dbhub_image        = "452258152479.dkr.ecr.ap-southeast-2.amazonaws.com/mdb/dbhub@sha256:1787a18cef3ea11d67377c55037724beba6ace34d10ca860f84bdfccc235896f"
  agent_image        = "452258152479.dkr.ecr.ap-southeast-2.amazonaws.com/mdb/bakery-agent@sha256:b08a098b8349a25eab4f31ae47c64463339e2368413f8f0630db453d77718aee"
  assistant_ui_image = "452258152479.dkr.ecr.ap-southeast-2.amazonaws.com/mdb/assistant-ui@sha256:cce74d2a08a7198ed02237cb70f28b0fb7d1fe7fd71861e48d50d0811dab92c7"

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
  cube_sql_password_arn     = "${local.ssm_account}/mdb/prod/cube/sql-password"
  dbhub_dsn_arn             = "${local.ssm_account}/mdb/prod/dbhub/postgres-dsn"
  openai_api_key_arn        = "${local.ssm_account}/mdb/prod/agent/openai-api-key"
  marmot_api_key_arn        = "${local.ssm_account}/mdb/prod/agent/marmot-api-key"
}
