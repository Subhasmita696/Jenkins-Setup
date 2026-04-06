variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "production"
  validation {
    condition     = contains(["dev", "staging", "production"], var.environment)
    error_message = "Environment must be dev, staging, or production."
  }
}

variable "project_name" {
  description = "Project name for resource naming"
  type        = string
  default     = "jenkins-org"
}

variable "vpc_cidr" {
  description = "CIDR block for VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "jenkins_master_instance_type" {
  description = "EC2 instance type for Jenkins Master"
  type        = string
  default     = "t3.large"
}

variable "jenkins_agent_instance_type" {
  description = "EC2 instance type for Jenkins Agents"
  type        = string
  default     = "t3.medium"
}

variable "jenkins_home_volume_size" {
  description = "EBS volume size for Jenkins home in GB"
  type        = number
  default     = 30
}

variable "min_agent_count" {
  description = "Minimum number of Jenkins agents"
  type        = number
  default     = 1
}

variable "max_agent_count" {
  description = "Maximum number of Jenkins agents"
  type        = number
  default     = 10
}

variable "desired_agent_count" {
  description = "Desired number of Jenkins agents"
  type        = number
  default     = 2
}

variable "enable_spot_instances" {
  description = "Use spot instances for cost optimization"
  type        = bool
  default     = true
}

variable "jenkins_admin_email" {
  description = "Jenkins admin email for notifications"
  type        = string
}

variable "organization_name" {
  description = "Organization name for Jenkins branding"
  type        = string
  default     = "ACME Corp"
}

variable "backup_retention_days" {
  description = "Number of days to retain backups"
  type        = number
  default     = 30
}

variable "enable_monitoring" {
  description = "Enable CloudWatch monitoring and alarms"
  type        = bool
  default     = true
}

variable "enable_https" {
  description = "Enable HTTPS for Jenkins"
  type        = bool
  default     = true
}

variable "certificate_arn" {
  description = "ARN of SSL certificate from ACM (required if enable_https=true)"
  type        = string
  default     = ""
}

variable "tags" {
  description = "Common tags for all resources"
  type        = map(string)
  default = {
    Environment = "production"
    ManagedBy   = "Terraform"
    Project     = "Jenkins"
  }
}

variable "jenkins_version" {
  description = "Jenkins version to install"
  type        = string
  default     = "2.462"
}

variable "backup_schedule" {
  description = "Cron schedule for backups (UTC)"
  type        = string
  default     = "0 2 * * *"  # 2 AM daily
}

variable "sns_topic_email" {
  description = "Email for SNS notifications"
  type        = string
  default     = ""
}

variable "enable_alb" {
  description = "Enable Application Load Balancer"
  type        = bool
  default     = true
}

variable "docker_image_registry" {
  description = "Docker registry URL for Jenkins agents"
  type        = string
  default     = ""
}
