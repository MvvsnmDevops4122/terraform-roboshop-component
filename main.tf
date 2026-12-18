

resource "aws_instance" "main" {
  ami           = local.ami_id      
  instance_type = "t3.micro"        

  subnet_id              = local.private_subnet_id 
  vpc_security_group_ids = [local.sg_id]  

  
  tags = merge(
    local.common_tags,
    {
      Name = "${local.common_name}-${var.component}"
    }
  )
}



resource "terraform_data" "main" {

  # Re-run provisioners when the EC2 instance ID changes
  triggers_replace = [
    aws_instance.main.id
  ]

  # SSH connection details for the Catalogue EC2 instance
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

  # Execute bootstrap script to configure Catalogue application
  provisioner "remote-exec" {
    inline = [
      "chmod +x /tmp/bootstrap.sh",
      "sudo sh /tmp/bootstrap.sh ${var.component} ${var.environment} ${var.app_version}"
    ]
  }
}




resource "aws_ec2_instance_state" "main" {
  instance_id = aws_instance.main.id # Catalogue EC2 instance ID
  state       = "stopped"                           # Stop the instance after configuration

  # Ensure application configuration completes before stopping
  depends_on = [terraform_data.main]
}




resource "aws_ami_from_instance" "main" {
  name               = "${local.common_name}-${var.component}-${var.app_version}-${aws_instance.main.id}" # AMI name
  source_instance_id = aws_instance.main.id # Source EC2 instance ID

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


resource "aws_launch_template" "main" {
  name = "${local.common_name}-${var.component}" # Launch Template name

  image_id      = aws_ami_from_instance.main.id # Use newly created Catalogue AMI
  instance_type = "t3.micro"                          # EC2 instance type

  # Terminate the instance when it is shut down
  instance_initiated_shutdown_behavior = "terminate"

  # Attach Catalogue Security Group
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



resource "aws_lb_target_group" "main" {
  name        = "${local.common_name}-${var.component}-TG" 
  target_type = "instance"                          
  port        = var.component == "frontend" ? 80 : 8080                               
  protocol    = "HTTP"                              
  vpc_id      = local.vpc_id                        

  deregistration_delay = 10 

  # Configure Target Group Health Check
  health_check {
    healthy_threshold   = 2         # Successful checks required to mark target healthy
    unhealthy_threshold = 2         # Failed checks required to mark target unhealthy
    timeout             = 5         # Maximum time to wait for a health check response
    interval            = 10        # Time between health checks
    matcher             = "200-299" # Successful HTTP response codes
    path                = var.component == "frontend" ? "/" : "/health"
    port                = var.component == "frontend" ? 80 : 8080
    protocol            = "HTTP"    # Health check protocol
  }
}




resource "aws_autoscaling_group" "main" {
  name                      = "${local.common_name}-${var.component}-ASG" # Auto Scaling Group name
  max_size                  = 5                                    # Maximum EC2 instances
  min_size                  = 1                                    # Minimum EC2 instances
  desired_capacity          = 2                                    # Start with two EC2 instances
  health_check_grace_period = 120                                  # Wait 120 seconds before acting on health check failures
  health_check_type         = "ELB"                                 # Use Load Balancer health checks
  force_delete              = true                                 # Allow deletion without waiting for instances to terminate

  # Attach Launch Template

  launch_template {
    id      = aws_launch_template.main.id # Catalogue Launch Template ID
    version = "$Latest"                        # Use the latest Launch Template version
  }

  # Select private subnets for launching EC2 instances
  vpc_zone_identifier = local.private_subnet_ids

  # Attach Catalogue Target Group
  target_group_arns = [aws_lb_target_group.main.arn]

  # Configure Instance Refresh
  instance_refresh {
    strategy = "Rolling" # Replace instances gradually

    preferences {
      min_healthy_percentage = 50 # Maintain at least 50% healthy instances during refresh
    }

    triggers = ["launch_template"] # Start refresh when Launch Template changes
  }

  
  # Apply Tags to Auto Scaling Group and EC2 Instances
  dynamic "tag" {
    for_each = merge(
      local.common_tags,
      {
        Name = "${local.common_name}-${var.component}"
      }
    )

    content {
      key                 = tag.key   # Tag name
      value               = tag.value # Tag value
      propagate_at_launch = true      # Apply tags to launched EC2 instances
    }
  }

 
  # Configure Delete Timeout

  timeouts {
    delete = "15m" # Wait up to 15 minutes for deletion
  }
}





resource "aws_autoscaling_policy" "main" {
  name                   = "${local.common_name}-${var.component}-policy" # Scaling policy name
  autoscaling_group_name = aws_autoscaling_group.main.name     # Attach policy to Catalogue ASG

  policy_type = "TargetTrackingScaling" # Automatically scale based on a target metric


  # Configure Target Tracking
  
  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization" # Monitor average CPU utilization
    }

    target_value = 75.0 # Maintain average CPU utilization around 75%
  }
}





resource "aws_lb_listener_rule" "main" {
  listener_arn = local.alb_listener_arn
  priority     = var.rule_priority                            # Rule priority



  action {
    type             = "forward"                         # Forward incoming requests
    target_group_arn = aws_lb_target_group.main.arn # Catalogue Target Group ARN
  }


  condition {
    host_header {
      values = ["local.host_headers"] # Match Catalogue hostname
      # catalogue.backend-alb-dev.daws92s.store
    }
  }
}



resource "terraform_data" "main-delete" {

  # Re-run when the Catalogue EC2 instance ID changes
  triggers_replace = [
    aws_instance.main.id
  ]

  # Wait until the Auto Scaling Policy is created
  depends_on = [aws_autoscaling_policy.main]

 

  provisioner "local-exec" {
    command = "aws ec2 terminate-instances --instance-ids ${aws_instance.main.id}"
  }
}
