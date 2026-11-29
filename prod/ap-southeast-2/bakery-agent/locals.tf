locals {
  name              = "mdb-prod-bakery-agent"
  capacity_provider = "FARGATE"

  agent_image = "452258152479.dkr.ecr.ap-southeast-2.amazonaws.com/mdb/bakery-agent@sha256:d2b6df4b1eac15f813522bda2e07738de350d1dab1b4d218bc3294ea6ec030c1"

  # The MCP servers the agent calls, found through Cloud Map.
  cube_mcp_url  = "http://cube-mcp.mdb.internal:8001/mcp"
  cube_mcp_port = 8001
  dbhub_mcp_url = "http://dbhub.mdb.internal:8080/mcp"
  dbhub_port    = 8080

  agent_model            = "gpt-6-luna"
  agent_reasoning_effort = "medium"

  # Created by hand with the CLI, never read by Terraform.
  openai_api_key_arn = "arn:aws:ssm:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:parameter/mdb/prod/agent/openai-api-key"
}
