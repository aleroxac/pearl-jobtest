terraform {
    backend "s3" {
        bucket         = "drafty-bird-terraform-state"
        key            = "production/terraform.tfstate"
        region         = "us-east-1"
        dynamodb_table = "drafty-bird-terraform-lock"
        encrypt        = true
    }
}
