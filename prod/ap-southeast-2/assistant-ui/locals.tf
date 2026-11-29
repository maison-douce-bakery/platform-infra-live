locals {
  name              = "mdb-prod-assistant-ui"
  capacity_provider = "FARGATE"

  ui_image = "452258152479.dkr.ecr.ap-southeast-2.amazonaws.com/mdb/assistant-ui@sha256:cce74d2a08a7198ed02237cb70f28b0fb7d1fe7fd71861e48d50d0811dab92c7"

  # The agent, found through Cloud Map.
  agent_url  = "http://bakery-agent.mdb.internal:8123/agent"
  agent_port = 8123
}
