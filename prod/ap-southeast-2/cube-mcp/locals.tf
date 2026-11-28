locals {
  name              = "mdb-prod-cube-mcp"
  capacity_provider = "FARGATE"

  cube_mcp_image = "452258152479.dkr.ecr.ap-southeast-2.amazonaws.com/mdb/cube-mcp@sha256:e57cf9499f9ce7566b364ce1d5d7882a7edbc5a3ae864dc2050a0552cfd28a07"

  # Cube registers itself under this name in the discovery stack's namespace.
  cube_api_url = "http://cube.mdb.internal:4000/cubejs-api/v1"
  cube_port    = 4000

  # Created by hand with the CLI, never read by Terraform. The same secret signs the JWTs Cube accepts.
  api_secret_arn = "arn:aws:ssm:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:parameter/mdb/prod/cube/api-secret"
}
