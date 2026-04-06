# Jenkins Agent Auto Scaling Group

locals {
  jenkins_agent_user_data = base64encode(templatefile("${path.module}/jenkins_agent_init.sh", {
    jenkins_master_url = var.enable_alb ? aws_lb.jenkins[0].dns_name : aws_instance.jenkins_master.private_ip
    jenkins_port       = 8080
    agent_port         = 50000
    s3_bucket          = aws_s3_bucket.jenkins.id
    log_group          = aws_cloudwatch_log_group.jenkins.name
    region             = var.aws_region
  }))
}

# Launch template for Jenkins agents
resource "aws_launch_template" "jenkins_agent" {
  name_prefix   = "jenkins-agent-"
  image_id      = data.aws_ami.amazon_linux_2.id
  instance_type = var.jenkins_agent_instance_type

  iam_instance_profile {
    name = aws_iam_instance_profile.jenkins_agent.name
  }

  user_data = locals.jenkins_agent_user_data

  monitoring {
    enabled = var.enable_monitoring
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    volume_size           = 30
    volume_type           = "gp3"
    encrypted             = true
    delete_on_termination = true
  }

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name = "${var.project_name}-jenkins-agent"
    }
  }

  tag_specifications {
    resource_type = "volume"
    tags = {
      Name = "${var.project_name}-jenkins-agent-volume"
    }
  }

  lifecycle {
    create_before_destroy = true
  }
}

# Auto Scaling Group for Jenkins agents
resource "aws_autoscaling_group" "jenkins_agent" {
  name                = "${var.project_name}-jenkins-agent-asg"
  vpc_zone_identifier = aws_subnet.private[*].id
  target_group_arns   = [aws_lb_target_group.jenkins_agents[0].arn]
  health_check_type   = "ELB"
  health_check_grace_period = 300

  min_size         = var.min_agent_count
  max_size         = var.max_agent_count
  desired_capacity = var.desired_agent_count

  launch_template {
    id      = aws_launch_template.jenkins_agent.id
    version = "$Latest"
  }

  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 50
    }
  }

  tag {
    key                 = "Name"
    value               = "${var.project_name}-jenkins-agent"
    propagate_at_launch = true
  }

  tag {
    key                 = "Role"
    value               = "jenkins-agent"
    propagate_at_launch = true
  }

  lifecycle {
    create_before_destroy = true
  }

  depends_on = [aws_instance.jenkins_master]
}

# Target group for Jenkins agents (for ALB)
resource "aws_lb_target_group" "jenkins_agents" {
  count            = var.enable_alb ? 1 : 0
  name_prefix      = "jagt-"
  port             = 50000
  protocol         = "TCP"
  vpc_id           = aws_vpc.jenkins.id
  target_type      = "instance"
  deregistration_delay = 30

  health_check {
    healthy_threshold   = 3
    unhealthy_threshold = 3
    timeout             = 3
    interval            = 30
    port                = "50000"
    protocol            = "TCP"
  }

  tags = {
    Name = "${var.project_name}-jenkins-agents-tg"
  }
}

# Scaling policies for CPU
resource "aws_autoscaling_policy" "scale_up" {
  name                   = "${var.project_name}-scale-up"
  scaling_adjustment     = 1
  adjustment_type        = "ChangeInCapacity"
  cooldown               = 300
  autoscaling_group_name = aws_autoscaling_group.jenkins_agent.name
}

resource "aws_cloudwatch_metric_alarm" "scale_up" {
  alarm_name          = "${var.project_name}-jenkins-scale-up"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = "300"
  statistic           = "Average"
  threshold           = "70"
  alarm_description   = "Scale up when agent CPU > 70%"
  alarm_actions       = [aws_autoscaling_policy.scale_up.arn]

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.jenkins_agent.name
  }
}

resource "aws_autoscaling_policy" "scale_down" {
  name                   = "${var.project_name}-scale-down"
  scaling_adjustment     = -1
  adjustment_type        = "ChangeInCapacity"
  cooldown               = 600
  autoscaling_group_name = aws_autoscaling_group.jenkins_agent.name
}

resource "aws_cloudwatch_metric_alarm" "scale_down" {
  alarm_name          = "${var.project_name}-jenkins-scale-down"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = "3"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = "300"
  statistic           = "Average"
  threshold           = "30"
  alarm_description   = "Scale down when agent CPU < 30%"
  alarm_actions       = [aws_autoscaling_policy.scale_down.arn]

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.jenkins_agent.name
  }
}

# Application Load Balancer
resource "aws_lb" "jenkins" {
  count           = var.enable_alb ? 1 : 0
  name_prefix     = "jnk-"
  internal        = false
  load_balancer_type = "application"
  security_groups = [aws_security_group.alb.id]
  subnets         = aws_subnet.public[*].id

  enable_deletion_protection = false
  enable_http2              = true

  tags = {
    Name = "${var.project_name}-jenkins-alb"
  }
}

# Target group for Jenkins Master
resource "aws_lb_target_group" "jenkins_master" {
  count            = var.enable_alb ? 1 : 0
  name_prefix      = "jmst-"
  port             = 8080
  protocol         = "HTTP"
  vpc_id           = aws_vpc.jenkins.id
  target_type     = "ip"
  deregistration_delay = 30

  health_check {
    healthy_threshold   = 2
    unhealthy_threshold = 2
    timeout             = 5
    interval            = 30
    path                = "/login"
    matcher             = "200-399"
    protocol            = "HTTP"
  }

  tags = {
    Name = "${var.project_name}-jenkins-master-tg"
  }
}

# Register Jenkins Master with target group
resource "aws_lb_target_group_attachment" "jenkins_master" {
  count            = var.enable_alb ? 1 : 0
  target_group_arn = aws_lb_target_group.jenkins_master[0].arn
  target_id        = aws_network_interface.jenkins_master.private_ip
  port             = 8080
}

# HTTP Listener (redirect to HTTPS)
resource "aws_lb_listener" "jenkins_http" {
  count            = var.enable_alb ? 1 : 0
  load_balancer_arn = aws_lb.jenkins[0].arn
  port             = 80
  protocol         = "HTTP"

  default_action {
    type = "redirect"

    redirect {
      port        = "443"
      protocol    = "HTTPS"
      status_code = "HTTP_301"
    }
  }
}

# HTTPS Listener
resource "aws_lb_listener" "jenkins_https" {
  count            = var.enable_alb && var.enable_https ? 1 : 0
  load_balancer_arn = aws_lb.jenkins[0].arn
  port             = 443
  protocol         = "HTTPS"
  certificate_arn  = var.certificate_arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.jenkins_master[0].arn
  }

  depends_on = [aws_lb_target_group.jenkins_master]
}

# ALB Logs to S3
resource "aws_s3_bucket_policy" "alb_logs" {
  count  = var.enable_alb ? 1 : 0
  bucket = aws_s3_bucket.jenkins.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::127311923021:root"  # ALB service account for us-east-1
        }
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.jenkins.arn}/*"
      }
    ]
  })
}

resource "aws_lb_logging" "jenkins" {
  count           = var.enable_alb ? 1 : 0
  load_balancer   = aws_lb.jenkins[0].arn
  bucket          = aws_s3_bucket.jenkins.id
  bucket_prefix   = "alb-logs"
  enabled         = true
}

# CloudWatch Alarms for ALB
resource "aws_cloudwatch_metric_alarm" "alb_target_health" {
  count               = var.enable_alb ? 1 : 0
  alarm_name          = "${var.project_name}-jenkins-alb-unhealthy-targets"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = "1"
  metric_name         = "UnHealthyHostCount"
  namespace           = "AWS/ApplicationELB"
  period              = "60"
  statistic           = "Average"
  threshold           = "1"
  alarm_description   = "Alert when ALB has unhealthy targets"
  treat_missing_data  = "notBreaching"

  dimensions = {
    LoadBalancer = aws_lb.jenkins[0].arn_suffix
    TargetGroup  = aws_lb_target_group.jenkins_master[0].arn_suffix
  }
}

# Outputs
output "jenkins_agent_asg_name" {
  value       = aws_autoscaling_group.jenkins_agent.name
  description = "Auto Scaling Group name for Jenkins agents"
}

output "alb_dns_name" {
  value       = var.enable_alb ? aws_lb.jenkins[0].dns_name : ""
  description = "DNS name of the Application Load Balancer"
}

output "alb_arn" {
  value       = var.enable_alb ? aws_lb.jenkins[0].arn : ""
  description = "ARN of the Application Load Balancer"
}

output "jenkins_master_url" {
  value       = var.enable_alb ? "https://${aws_lb.jenkins[0].dns_name}" : "http://${aws_instance.jenkins_master.private_ip}:8080"
  description = "URL to access Jenkins"
}
