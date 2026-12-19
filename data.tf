```hcl
# --------------------------------------------------------
# Retrieve Latest Amazon Machine Image (AMI)
# --------------------------------------------------------

data "aws_ami" "ami" {
  most_recent = true             # Select the latest matching AMI
  owners      = ["973714476881"] # Specify the AMI owner account ID

  # Filter the AMI by name
  filter {
    name   = "name"
    values = ["Redhat-9-DevOps-Practice"]
  }

  # Select AMIs that use HVM virtualization
  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}


# --------------------------------------------------------
# Retrieve Component Security Group ID from SSM
# --------------------------------------------------------

data "aws_ssm_parameter" "sg_id" {
  name = "/${var.project}/${var.environment}/${var.component}_sg_id"
}


# --------------------------------------------------------
# Retrieve Private Subnet IDs from SSM
# --------------------------------------------------------

data "aws_ssm_parameter" "private_subnet_ids" {
  name = "/${var.project}/${var.environment}/private_subnet_ids"
}


# --------------------------------------------------------
# Retrieve VPC ID from SSM
# --------------------------------------------------------

data "aws_ssm_parameter" "vpc_id" {
  name = "/${var.project}/${var.environment}/vpc_id"
}


# --------------------------------------------------------
# Retrieve Backend ALB Listener ARN from SSM
# --------------------------------------------------------

data "aws_ssm_parameter" "backend_alb_listener_arn" {
  name = "/${var.project}/${var.environment}/backend_alb_listener_arn"
}


# --------------------------------------------------------
# Retrieve Frontend ALB Listener ARN from SSM
# --------------------------------------------------------

data "aws_ssm_parameter" "frontend_alb_listener_arn" {
  name = "/${var.project}/${var.environment}/frontend_alb_listener_arn"
}
```