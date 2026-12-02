variable "instance_type" {
  description = "EC2 instance size for the Auto Scaling Group"
  type        = string
  default     = "t3.micro"
}

variable "s3_bucket_name" {
  description = "S3 bucket storing the zipped Node.js artifact"
  type        = string
  default     = "keval-cloudserver-artifacts-123"
}

variable "asg_min_size" {
  description = "Minimum number of EC2 instances in the ASG"
  type        = number
  default     = 1
}

variable "asg_max_size" {
  description = "Maximum number of EC2 instances in the ASG"
  type        = number
  default     = 2

}