resource "aws_security_group" "alb" {
  name        = "${local.name}-alb"
  description = "Public ALB ${local.name}"
  vpc_id      = data.aws_vpc.this.id

  tags = { Name = "${local.name}-alb" }
}

resource "aws_vpc_security_group_ingress_rule" "https" {
  security_group_id = aws_security_group.alb.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  description       = "HTTPS from the internet"
}

resource "aws_vpc_security_group_ingress_rule" "http" {
  security_group_id = aws_security_group.alb.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  description       = "HTTP from the internet, redirected to HTTPS"
}

resource "aws_vpc_security_group_egress_rule" "to_targets" {
  security_group_id = aws_security_group.alb.id
  cidr_ipv4         = data.aws_vpc.this.cidr_block
  ip_protocol       = "tcp"
  from_port         = local.target_port
  to_port           = local.target_port
  description       = "Targets inside the VPC"
}

resource "aws_vpc_security_group_egress_rule" "to_ui" {
  security_group_id = aws_security_group.alb.id
  cidr_ipv4         = data.aws_vpc.this.cidr_block
  ip_protocol       = "tcp"
  from_port         = local.ui_port
  to_port           = local.ui_port
  description       = "UI targets inside the VPC"
}

# The sign-in is done by the load balancer itself: it presents the code to the Cognito token endpoint and reads the user info endpoint.
resource "aws_vpc_security_group_egress_rule" "to_idp" {
  security_group_id = aws_security_group.alb.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  description       = "Cognito token and user info endpoints"
}

resource "aws_lb" "this" {
  name                       = local.name
  load_balancer_type         = "application"
  internal                   = false
  ip_address_type            = "ipv4"
  subnets                    = data.aws_subnets.public.ids
  security_groups            = [aws_security_group.alb.id]
  drop_invalid_header_fields = true

  # The assistant streams its answers: a long pause while the model thinks must not close the connection.
  idle_timeout = 180

  # Deletion protection stays on; switch it off before destroying the stack.
  enable_deletion_protection = true
}

resource "aws_lb_target_group" "dagu" {
  name                 = "mdb-prod-dagu"
  target_type          = "ip"
  protocol             = "HTTP"
  port                 = local.target_port
  vpc_id               = data.aws_vpc.this.id
  deregistration_delay = 30

  health_check {
    path    = "/api/v1/health"
    matcher = "200"
  }
}

resource "aws_lb_target_group" "marmot" {
  name                 = "mdb-prod-marmot"
  target_type          = "ip"
  protocol             = "HTTP"
  port                 = local.target_port
  vpc_id               = data.aws_vpc.this.id
  deregistration_delay = 30

  health_check {
    path    = "/readyz"
    matcher = "200"
  }
}

resource "aws_lb_target_group" "ui" {
  name                 = "mdb-prod-assistant-ui"
  target_type          = "ip"
  protocol             = "HTTP"
  port                 = local.ui_port
  vpc_id               = data.aws_vpc.this.id
  deregistration_delay = 30

  health_check {
    path    = "/api/health"
    matcher = "200"
  }
}

resource "aws_lb_listener" "https" {
  load_balancer_arn = aws_lb.this.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-Res-2021-06"
  certificate_arn   = data.aws_acm_certificate.this.arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.dagu.arn
  }
}

resource "aws_lb_listener_certificate" "marmot" {
  listener_arn    = aws_lb_listener.https.arn
  certificate_arn = data.aws_acm_certificate.marmot.arn
}

resource "aws_lb_listener_rule" "marmot" {
  listener_arn = aws_lb_listener.https.arn
  priority     = 10

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.marmot.arn
  }

  condition {
    host_header {
      values = [local.marmot_domain_name]
    }
  }
}

resource "aws_lb_listener_certificate" "ui" {
  listener_arn    = aws_lb_listener.https.arn
  certificate_arn = data.aws_acm_certificate.ui.arn
}

# Nothing reaches the UI before the user has signed in with Cognito: the first action sends anyone without a session to the sign-in page.
resource "aws_lb_listener_rule" "ui" {
  listener_arn = aws_lb_listener.https.arn
  priority     = 20

  action {
    type  = "authenticate-cognito"
    order = 1

    authenticate_cognito {
      user_pool_arn              = one(data.aws_cognito_user_pools.this.arns)
      user_pool_client_id        = data.aws_cognito_user_pool_clients.this.client_ids[index(data.aws_cognito_user_pool_clients.this.client_names, local.user_pool_client)]
      user_pool_domain           = local.cognito_domain
      scope                      = "openid"
      on_unauthenticated_request = "authenticate"
      session_timeout            = 28800
    }
  }

  action {
    type             = "forward"
    order            = 2
    target_group_arn = aws_lb_target_group.ui.arn
  }

  condition {
    host_header {
      values = [local.ui_domain_name]
    }
  }
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.this.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type = "redirect"

    redirect {
      port        = "443"
      protocol    = "HTTPS"
      status_code = "HTTP_301"
    }
  }
}

resource "aws_route53_record" "dagu" {
  zone_id = data.aws_route53_zone.this.zone_id
  name    = local.domain_name
  type    = "A"

  alias {
    name                   = aws_lb.this.dns_name
    zone_id                = aws_lb.this.zone_id
    evaluate_target_health = true
  }
}

resource "aws_route53_record" "marmot" {
  zone_id = data.aws_route53_zone.this.zone_id
  name    = local.marmot_domain_name
  type    = "A"

  alias {
    name                   = aws_lb.this.dns_name
    zone_id                = aws_lb.this.zone_id
    evaluate_target_health = true
  }
}

resource "aws_route53_record" "ui" {
  zone_id = data.aws_route53_zone.this.zone_id
  name    = local.ui_domain_name
  type    = "A"

  alias {
    name                   = aws_lb.this.dns_name
    zone_id                = aws_lb.this.zone_id
    evaluate_target_health = true
  }
}
