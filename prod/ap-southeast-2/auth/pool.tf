# Sign-in for the web UIs behind the load balancer. Only the owner has an account, created by an admin: no self sign-up.
resource "aws_cognito_user_pool" "this" {
  name                = local.name
  user_pool_tier      = "LITE"
  deletion_protection = "ACTIVE"

  username_attributes      = ["email"]
  auto_verified_attributes = ["email"]

  mfa_configuration = "ON"

  software_token_mfa_configuration {
    enabled = true
  }

  admin_create_user_config {
    allow_admin_create_user_only = true
  }

  password_policy {
    minimum_length                   = 14
    require_lowercase                = true
    require_uppercase                = true
    require_numbers                  = true
    require_symbols                  = true
    temporary_password_validity_days = 3
  }

  account_recovery_setting {
    recovery_mechanism {
      name     = "verified_email"
      priority = 1
    }
  }

  email_configuration {
    email_sending_account = "COGNITO_DEFAULT"
  }
}

# The load balancer needs an app client with a secret; it uses the authorization code flow.
resource "aws_cognito_user_pool_client" "ui" {
  name         = "assistant-ui"
  user_pool_id = aws_cognito_user_pool.this.id

  generate_secret = true

  allowed_oauth_flows_user_pool_client = true
  allowed_oauth_flows                  = ["code"]
  allowed_oauth_scopes                 = ["openid"]
  supported_identity_providers         = ["COGNITO"]
  callback_urls                        = ["https://${local.ui_domain_name}/oauth2/idpresponse"]

  prevent_user_existence_errors = "ENABLED"
  enable_token_revocation       = true

  refresh_token_validity = 7

  token_validity_units {
    refresh_token = "days"
  }
}

# The host of the sign-in page.
resource "aws_cognito_user_pool_domain" "this" {
  domain       = "${local.name}-${data.aws_caller_identity.current.account_id}"
  user_pool_id = aws_cognito_user_pool.this.id
}
