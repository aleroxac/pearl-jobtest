variable "aws_region" {
    description = "AWS region for deployment"
    type        = string
    default     = "us-east-1"
}

variable "project_name" {
    description = "Project name used for tagging and naming"
    type        = string
    default     = "drafty-bird"
}

variable "environment" {
    description = "Deployment environment"
    type        = string
    default     = "production"
}