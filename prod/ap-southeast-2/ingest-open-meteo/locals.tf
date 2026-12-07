locals {
  name = "mdb-prod-ingest-open-meteo"

  # The bucket comes from the datalake stack.
  datalake_bucket_name = "mdb-prod-datalake-${data.aws_caller_identity.current.account_id}-${data.aws_region.current.region}"

  # Bump after each image build.
  ingest_image_digest = "sha256:b18aaf217fa0c8b0fedb5a729f88fee4c76acc7756ed9ab6bd04968d6015819b"

  image_uri = "${data.aws_caller_identity.current.account_id}.dkr.ecr.${data.aws_region.current.region}.amazonaws.com/mdb/ingest-open-meteo@${local.ingest_image_digest}"
}
