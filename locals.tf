locals {
  # Retrieve the AMI ID
  ami_id = data.aws_ami.ami.id

  # Retrieve the component Security Group ID
  sg_id = data.aws_ssm_parameter.sg_id.value

  # Retrieve the first private subnet ID
  private_subnet_id = split(",", data.aws_ssm_parameter.private_subnet_ids.value)[0]

  # Convert the comma-separated private subnet IDs into a list
  private_subnet_ids = split(",", data.aws_ssm_parameter.private_subnet_ids.value)

  # Create a common name using project and environment
  common_name = "${var.project}-${var.environment}"

  # Define common tags for AWS resources
  common_tags = {
    Project     = var.project
    Environment = var.environment
    Terraform   = "true"
  }

  # Retrieve the VPC ID
  vpc_id = data.aws_ssm_parameter.vpc_id.value

  # Retrieve the Backend ALB listener ARN
  backend_alb_listener_arn = data.aws_ssm_parameter.backend_alb_listener_arn.value

  # Retrieve the Frontend ALB listener ARN
  frontend_alb_listener_arn = data.aws_ssm_parameter.frontend_alb_listener_arn.value

  # Select the ALB listener ARN based on the component
  alb_listener_arn = var.component == "frontend" ? local.frontend_alb_listener_arn : local.backend_alb_listener_arn

  # Set the host header based on the component
  host_headers = var.component == "frontend" ? "${var.project}-${var.environment}.${var.domain_name}" : "${var.component}.backend-alb-${var.environment}.${var.domain_name}"
}
