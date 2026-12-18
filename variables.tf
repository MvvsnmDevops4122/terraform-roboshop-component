
# Project name
variable "project" {
  default = "roboshop"
}

# Environment name (dev, uat, prod)
variable "environment" {
  default = "dev"
}

# Route 53 Hosted Zone ID
variable "zone_id" {
  default = "Z076746614D87GD4SF3TG"
}

# Domain name used for DNS records
variable "domain_name" {
  default = "mvvsnm.online"
}

# Application version
variable "app_version" {
  default = "v4"
}


variable "component" {
  type = string
}

variable "rule_priority" {
  type = number
}