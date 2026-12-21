variable "aws_region" {
  description = "AWS region to build in"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Prefix used in resource names and the Project tag"
  type        = string
  default     = "alarm-states-lab"
}

variable "alert_email" {
  description = "Email address that receives the SNS notifications for all three alarm states"
  type        = string

  validation {
    condition     = can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", var.alert_email))
    error_message = "alert_email must look like an email address."
  }
}

variable "missing_data_behavior" {
  description = "How the alarms treat missing data: missing, notBreaching, breaching or ignore"
  type        = string
  default     = "missing"

  validation {
    condition     = contains(["missing", "notBreaching", "breaching", "ignore"], var.missing_data_behavior)
    error_message = "missing_data_behavior must be one of: missing, notBreaching, breaching, ignore."
  }
}

variable "instance_type" {
  description = "EC2 instance type for the test server"
  type        = string
  default     = "t3.micro"
}

variable "cpu_threshold" {
  description = "Average CPU percentage above which the CPU alarm fires"
  type        = number
  default     = 70
}