locals {
  name        = "mdb-prod-edge"
  domain_name = "dagu.datawithme.qd.je"
  zone_name   = "datawithme.qd.je"

  marmot_domain_name = "marmot.datawithme.qd.je"
  ui_domain_name     = "ai.datawithme.qd.je"

  # Dagu and Marmot tasks listen on this port; their security groups belong to their own stacks.
  target_port = 8080

  # The assistant UI listens on this port.
  ui_port = 3000

  # Sign-in for the UI: the user pool, app client and domain come from the auth stack.
  user_pool_name   = "mdb-prod"
  user_pool_client = "assistant-ui"
  cognito_domain   = "mdb-prod-${data.aws_caller_identity.current.account_id}"
}
