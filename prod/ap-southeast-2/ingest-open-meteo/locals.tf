locals {
  name = "mdb-prod-ingest-open-meteo"

  # The bucket comes from the datalake stack.
  datalake_bucket_name = "mdb-prod-datalake-${data.aws_caller_identity.current.account_id}-${data.aws_region.current.region}"

  # Bump after each image build.
  ingest_image_digest = "sha256:f8985ea2031e2bcd42a381687f0fa460f56d566d029322b2b3670efaeb850ddb"

  image_uri = "${data.aws_caller_identity.current.account_id}.dkr.ecr.${data.aws_region.current.region}.amazonaws.com/mdb/ingest-open-meteo@${local.ingest_image_digest}"
}
