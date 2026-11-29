locals {
  name = "mdb-prod"

  # The public host of the assistant UI: after the login Cognito sends the browser back to the load balancer under this name.
  ui_domain_name = "ai.datawithme.qd.je"
}
