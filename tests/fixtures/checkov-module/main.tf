terraform {
  required_version = "~> 1.9"
}

provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "public" {
  bucket = "example-public-bucket"
  acl    = "public-read"
}
