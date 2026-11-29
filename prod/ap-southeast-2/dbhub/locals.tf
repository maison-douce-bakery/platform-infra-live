locals {
  name              = "mdb-prod-dbhub"
  capacity_provider = "FARGATE"

  dbhub_image = "452258152479.dkr.ecr.ap-southeast-2.amazonaws.com/mdb/dbhub@sha256:595d826272701fc632b1ccc023301757966fe91267aa59b9455c04b0f038ed7a"

  # Port of Cube's SQL API, which the connection string points to.
  cube_sql_port = 15432

  # Created by hand with the CLI, never read by Terraform. The connection string holds the password of Cube's SQL user.
  cube_dsn_arn = "arn:aws:ssm:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:parameter/mdb/prod/dbhub/cube-dsn"
}
