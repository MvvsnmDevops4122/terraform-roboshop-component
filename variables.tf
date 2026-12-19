
# --------------------------------------------------------
# Project Name
# --------------------------------------------------------

variable "project" {
  default = "roboshop" # Name of the project
}


# --------------------------------------------------------
# Environment Name
# --------------------------------------------------------

variable "environment" {
  default = "dev" # Deployment environment (dev, uat, prod)
}


# --------------------------------------------------------
# Route 53 Hosted Zone ID
# --------------------------------------------------------

variable "zone_id" {
  default = "Z076746614D87GD4SF3TG" # Hosted Zone ID for the domain
}


# --------------------------------------------------------
# Domain Name
# --------------------------------------------------------

variable "domain_name" {
  default = "mvvsnm.online" # Domain name used for DNS records
}


# --------------------------------------------------------
# Application Version
# --------------------------------------------------------

variable "app_version" {
  default = "v4" # Version of the application to deploy
}


# --------------------------------------------------------
# Component Name
# --------------------------------------------------------

variable "component" {
  type = string # Name of the application component
}


# --------------------------------------------------------
# ALB Listener Rule Priority
# --------------------------------------------------------

variable "rule_priority" {
  type = number # Priority of the ALB listener rule
}
