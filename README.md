# platform-infra-live

Live AWS infrastructure, one Terraform state per stack, laid out as `<env>/<region>/<stack>/`.

| Stack | Creates |
|---|---|
| `prod/ap-southeast-2/network` | VPC `10.10.0.0/16` from the `vpc` module: public, private and database subnets, no NAT gateway |
| `prod/ap-southeast-2/rds` | PostgreSQL 18 `mdb-prod` (`db.t4g.micro`, single-AZ) in the database subnets, from the `rds-postgres` module |
| `prod/ap-southeast-2/ecs` | Fargate ECS cluster `mdb-prod` with the FARGATE and FARGATE_SPOT capacity providers, from the `ecs-cluster` module |
| `prod/ap-southeast-2/discovery` | Cloud Map private DNS namespace `mdb.internal`, attached to the VPC: services register their task IPs there and are reached as `<service>.mdb.internal` from inside the VPC |
| `prod/ap-southeast-2/commerce` | Database `bakery` and role `commerce` on `mdb-prod` for the `commerce-api` application, its login in Secrets Manager, created by a `db-init` task |
| `prod/ap-southeast-2/datalake` | S3 bucket `mdb-prod-datalake-<account>-<region>` for raw data: versioned, encrypted, private, never destroyed by Terraform |
| `prod/ap-southeast-2/ingest-open-meteo` | Lambda (arm64 container image from ECR `mdb/ingest-open-meteo`, pinned by digest) that lands Open-Meteo raw files under `raw/open_meteo/` in the datalake bucket. No schedule: Dagu invokes it. Needs the `datalake` stack |
| `prod/ap-southeast-2/certificate` | ACM certificates for `dagu.datawithme.qd.je`, `marmot.datawithme.qd.je`, `cube.datawithme.qd.je` and `ai.datawithme.qd.je`, validated by DNS in the Route 53 zone `datawithme.qd.je`. Never destroyed |
| `prod/ap-southeast-2/auth` | Amazon Cognito user pool `mdb-prod` (Lite tier, admin-created users only, TOTP MFA required, deletion protection on), its app client `assistant-ui` for the load balancer's sign-in (authorization code flow, callback `https://ai.datawithme.qd.je/oauth2/idpresponse`) and the sign-in page domain. Users are created with the CLI (`aws cognito-idp admin-create-user`), never in Terraform. Never destroyed |
| `prod/ap-southeast-2/edge` | Public Application Load Balancer `mdb-prod-edge` (HTTPS on 443, HTTP redirects) with the target groups `mdb-prod-dagu`, `mdb-prod-marmot` and `mdb-prod-assistant-ui`, host rules for `marmot.datawithme.qd.je` and `ai.datawithme.qd.je` (the UI rule signs users in with the Cognito user pool before it forwards) and the DNS records `dagu.datawithme.qd.je`, `marmot.datawithme.qd.je` and `ai.datawithme.qd.je`. The idle timeout is 180 seconds, for the streamed answers. Needs the `certificate` and `auth` stacks |
| `prod/ap-southeast-2/data-platform` | Dagu as a Fargate task (public subnet, no inbound, ECS Exec) with its state on an encrypted, backed-up EFS file system, from the `ecs-service` module. DAGs come from `data-orchestration` through Git Sync; the `dbt` and `dp_loader` database users, the read-only `marmot_reader` and `cube_ro` users and schema `raw` are created here, their passwords live in SSM Parameter Store (set by hand). The task role can invoke the ingest Lambda and read `raw/open_meteo/` in the datalake bucket. Needs the database `bakery` and the `datalake` stack |
| `prod/ap-southeast-2/marmot` | Marmot data catalog as a Fargate task (public subnet, reached through the edge stack's ALB, ECS Exec) from the `ecs-service` module, with its state in the database `marmot` on RDS. The database password and encryption key live in SSM Parameter Store (set by hand); the role and database come from `data-platform`. Needs the `edge` and `data-platform` stacks |
| `prod/ap-southeast-2/cube` | Cube (semantic layer) as a Fargate task (public subnet, no inbound, ECS Exec) from the `ecs-service` module, with the image from ECR `mdb/cube` pinned by digest. It reads the schemas `bakery` and `marts` as the read-only role `cube_ro`; the database password and the API secret live in SSM Parameter Store (set by hand), and the role comes from `data-platform`. It registers in the `discovery` namespace as `cube.mdb.internal` and serves the SQL API on port 15432 (user `cube`, password in SSM `/mdb/prod/cube/sql-password`). Needs the `data-platform` and `discovery` stacks |
| `prod/ap-southeast-2/cube-mcp` | The Cube MCP server (ECR `mdb/cube-mcp`, pinned by digest) as a Fargate task (public subnet, no inbound, ECS Exec) from the `ecs-service` module. It calls Cube at `cube.mdb.internal` with a JWT signed with the SSM parameter `/mdb/prod/cube/api-secret`, and adds its security group to the ingress of Cube's. It registers as `cube-mcp.mdb.internal`. Needs the `cube` and `discovery` stacks |
| `prod/ap-southeast-2/dbhub` | DBHub (ECR `mdb/dbhub`, pinned by digest) as a Fargate task (public subnet, no inbound, ECS Exec) from the `ecs-service` module: read-only SQL tools over Cube's SQL API. The connection string, with the password of Cube's SQL user, lives in SSM Parameter Store (set by hand). Registers as `dbhub.mdb.internal` and adds its security group to the ingress of Cube's on the SQL port. Needs the `cube` and `discovery` stacks |
| `prod/ap-southeast-2/bakery-agent` | The AI agent (ECR `mdb/bakery-agent`, pinned by digest) as a Fargate task (public subnet, no inbound, ECS Exec) from the `ecs-service` module. It calls OpenAI with a key in SSM Parameter Store (set by hand) and the Cube MCP server and DBHub at `cube-mcp.mdb.internal` and `dbhub.mdb.internal`, whose security groups it is added to. Registers as `bakery-agent.mdb.internal`. Needs the `cube-mcp`, `dbhub` and `discovery` stacks |
| `prod/ap-southeast-2/assistant-ui` | The chat web UI (ECR `mdb/assistant-ui`, pinned by digest) as a Fargate task (public subnet, no inbound, ECS Exec) from the `ecs-service` module. It is public at `https://ai.datawithme.qd.je` through the edge stack's load balancer, behind the Cognito sign-in, and its server side forwards chat requests to the agent at `bakery-agent.mdb.internal`, whose security group it is added to. Needs the `edge` and `bakery-agent` stacks |
| `prod/ap-southeast-2/data-apps` | One Fargate task (0.5 vCPU, 2 GiB, public subnet, ECS Exec) that runs six containers from the `ecs-service` module: Marmot, Cube, the Cube MCP server, DBHub, the AI agent and the chat UI. Marmot and the chat UI are reached through the edge stack's ALB; the containers reach each other on the loopback address; every secret is read from SSM Parameter Store (set by hand). Replaces the six single-container stacks above. Needs the `data-platform` stack |

## Making a change

Merging to `main` deploys. Nobody applies from a laptop.

1. Create a branch and edit the stack.
2. Open a PR. CI runs static checks on every stack and a read-only `plan` for the stacks you changed. Read the plan summary.
3. Merge with rebase. CI applies only the changed stacks on `main` through the `prod` environment, which only `main` can use. A change under `.github/`, to `backend.hcl` or to `.tflint.hcl` counts as a change to every stack.

To check for drift while prod is up, run the workflow manually: it plans every stack and the plan fails if live AWS no longer matches `main`.

To plan locally with an admin session:

```bash
cd prod/ap-southeast-2/network
terraform init -backend-config=../../../backend.hcl
terraform plan
```

## Adding a stack

Create `<env>/<region>/<stack>/` with a `backend.tf` that sets only `key`
(`platform-infra-live/<env>/<region>/<stack>/terraform.tfstate`). The rest of the backend comes from
`backend.hcl`. Add the stack to the workflow and its plan check to `platform-github`.
