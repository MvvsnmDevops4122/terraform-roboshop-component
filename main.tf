
# --------------------------------------------------------
# Create EC2 Instance
# --------------------------------------------------------

resource "aws_instance" "main" {
  ami           = local.ami_id
  instance_type = "t3.micro"

  subnet_id              = local.private_subnet_id
  vpc_security_group_ids = [local.sg_id]

  # Assign common tags and instance name
  tags = merge(
    local.common_tags,
    {
      Name = "${local.common_name}-${var.component}"
    }
  )
}


# --------------------------------------------------------
# Configure EC2 Instance Using Ansible
# --------------------------------------------------------

resource "terraform_data" "main" {

  # Re-run provisioners when the EC2 instance ID changes
  triggers_replace = [
    aws_instance.main.id
  ]

  # Configure SSH connection to the EC2 instance
  connection {
    type     = "ssh"
    user     = "ec2-user"
    password = "DevOps321"
    host     = aws_instance.main.private_ip
  }

  # Copy bootstrap script to the EC2 instance
  provisioner "file" {
    source      = "${path.module}/bootstrap.sh"
    destination = "/tmp/bootstrap.sh"
  }

  # Execute bootstrap script to configure the application
  provisioner "remote-exec" {
    inline = [
      "chmod +x /tmp/bootstrap.sh",
      "sudo sh /tmp/bootstrap.sh ${var.component} ${var.environment} ${var.app_version}"
    ]
  }
}


# --------------------------------------------------------
# Stop EC2 Instance After Configuration
# --------------------------------------------------------

resource "aws_ec2_instance_state" "main" {
  instance_id = aws_instance.main.id
  state       = "stopped"

  # Wait until application configuration is complete
  depends_on = [terraform_data.main]
}


# --------------------------------------------------------
# Create AMI From Configured EC2 Instance
# --------------------------------------------------------

resource "aws_ami_from_instance" "main" {
  name               = "${local.common_name}-${var.component}-${var.app_version}-${aws_instance.main.id}"
  source_instance_id = aws_instance.main.id

  # Create AMI after stopping the source instance
  depends_on = [aws_ec2_instance_state.main]

  # Assign common tags and AMI name
  tags = merge(
    local.common_tags,
    {
      Name = "${local.common_name}-${var.component}-${var.app_version}-${aws_instance.main.id}"
    }
  )
}


# --------------------------------------------------------
# Create Launch Template
# --------------------------------------------------------

resource "aws_launch_template" "main" {
  name = "${local.common_name}-${var.component}"

  image_id      = aws_ami_from_instance.main.id
  instance_type = "t3.micro"

  # Terminate the instance when it is shut down
  instance_initiated_shutdown_behavior = "terminate"

  # Attach the component Security Group
  vpc_security_group_ids = [local.sg_id]

  # Update the default Launch Template version when configuration changes
  update_default_version = true

  # Apply tags to EC2 instances launched using this template
  tag_specifications {
    resource_type = "instance"

    tags = merge(
      local.common_tags,
      {
        Name = "${local.common_name}-${var.component}"
      }
    )
  }

  # Apply tags to EBS volumes created with EC2 instances
  tag_specifications {
    resource_type = "volume"

    tags = merge(
      local.common_tags,
      {
        Name = "${local.common_name}-${var.component}"
      }
    )
  }
}


# --------------------------------------------------------
# Create Application Load Balancer Target Group
# --------------------------------------------------------

resource "aws_lb_target_group" "main" {
  name        = "${local.common_name}-${var.component}-TG"
  target_type = "instance"
  port        = var.component == "frontend" ? 80 : 8080
  protocol    = "HTTP"
  vpc_id      = local.vpc_id

  # Wait 10 seconds before completing target deregistration
  deregistration_delay = 10

  # Configure Target Group Health Check
  health_check {
    healthy_threshold   = 2
    unhealthy_threshold = 2
    timeout             = 5
    interval            = 10
    matcher             = "200-299"
    path                = var.component == "frontend" ? "/" : "/health"
    port                = var.component == "frontend" ? 80 : 8080
    protocol            = "HTTP"
  }
}


# --------------------------------------------------------
# Create Auto Scaling Group
# --------------------------------------------------------

resource "aws_autoscaling_group" "main" {
  name                      = "${local.common_name}-${var.component}-ASG"
  max_size                  = 5
  min_size                  = 1
  desired_capacity          = 1
  health_check_grace_period = 120
  health_check_type         = "ELB"
  force_delete              = true

  # Attach Launch Template
  launch_template {
    id      = aws_launch_template.main.id
    version = "$Latest"
  }

  # Select private subnets for launching EC2 instances
  vpc_zone_identifier = local.private_subnet_ids

  # Attach Target Group to Auto Scaling Group
  target_group_arns = [aws_lb_target_group.main.arn]

  # Configure Instance Refresh
  instance_refresh {
    strategy = "Rolling"

    preferences {
      min_healthy_percentage = 50
    }

    triggers = ["launch_template"]
  }

  # Apply tags to Auto Scaling Group and launched EC2 instances
  dynamic "tag" {
    for_each = merge(
      local.common_tags,
      {
        Name = "${local.common_name}-${var.component}"
      }
    )

    content {
      key                 = tag.key
      value               = tag.value
      propagate_at_launch = true
    }
  }

  # Configure deletion timeout
  timeouts {
    delete = "15m"
  }
}


# --------------------------------------------------------
# Create Auto Scaling Policy
# --------------------------------------------------------

resource "aws_autoscaling_policy" "main" {
  name                   = "${local.common_name}-${var.component}-policy"
  autoscaling_group_name = aws_autoscaling_group.main.name

  policy_type = "TargetTrackingScaling"

  # Configure Target Tracking Based on CPU Utilization
  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }

    # Maintain average CPU utilization around 75%
    target_value = 75.0
  }
}


# --------------------------------------------------------
# Create ALB Listener Rule
# --------------------------------------------------------

resource "aws_lb_listener_rule" "main" {
  listener_arn = local.alb_listener_arn
  priority     = var.rule_priority

  # Forward matching requests to the component Target Group
  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.main.arn
  }

  # Match incoming requests using the component hostname
  condition {
    host_header {
      values = [local.host_headers]
    }
  }
}


# --------------------------------------------------------
# Terminate Original EC2 Instance
# --------------------------------------------------------

resource "terraform_data" "main-delete" {

  # Re-run when the original EC2 instance ID changes
  triggers_replace = [
    aws_instance.main.id
  ]

  # Wait until the Auto Scaling Policy is created
  depends_on = [aws_autoscaling_policy.main]

  # Terminate the original EC2 instance after AMI and ASG creation
  provisioner "local-exec" {
    command = "aws ec2 terminate-instances --instance-ids ${aws_instance.main.id}"
  }
}
