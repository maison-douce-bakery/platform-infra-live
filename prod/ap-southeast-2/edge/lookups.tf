# Other stacks are found by name and tag, never by remote state.
data "aws_vpc" "this" {
  tags = { Name = "mdb-prod-vpc" }
}

data "aws_subnets" "public" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.this.id]
  }

  tags = { Tier = "public" }
}

data "aws_acm_certificate" "this" {
  domain      = local.domain_name
  statuses    = ["ISSUED"]
  most_recent = true
}

data "aws_acm_certificate" "marmot" {
  domain      = local.marmot_domain_name
  statuses    = ["ISSUED"]
  most_recent = true
}

data "aws_acm_certificate" "ui" {
  domain      = local.ui_domain_name
  statuses    = ["ISSUED"]
  most_recent = true
}

data "aws_caller_identity" "current" {}

# Created by the auth stack, which is applied first.
data "aws_cognito_user_pools" "this" {
  name = local.user_pool_name
}

data "aws_cognito_user_pool_clients" "this" {
  user_pool_id = one(data.aws_cognito_user_pools.this.ids)
}

data "aws_route53_zone" "this" {
  name         = local.zone_name
  private_zone = false
}
