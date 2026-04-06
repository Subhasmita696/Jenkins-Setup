# Jenkins Master EC2 Instance

# User data script for Jenkins Master initialization
locals {
  jenkins_master_user_data = base64encode(templatefile("${path.module}/jenkins_master_init.sh", {
    jenkins_version = var.jenkins_version
    admin_email     = var.jenkins_admin_email
    organization    = var.organization_name
    s3_bucket       = aws_s3_bucket.jenkins.id
    log_group       = aws_cloudwatch_log_group.jenkins.name
    region          = var.aws_region
  }))
}

# Elastic IP for Jenkins Master
resource "aws_eip" "jenkins_master" {
  domain               = "vpc"
  depends_on           = [aws_internet_gateway.jenkins]
  tags = {
    Name = "${var.project_name}-jenkins-master-eip"
  }
}

# Network Interface for Jenkins Master
resource "aws_network_interface" "jenkins_master" {
  subnet_id           = aws_subnet.private[0].id
  security_groups     = [aws_security_group.jenkins_master.id]
  private_ip          = "10.0.10.10"

  tags = {
    Name = "${var.project_name}-jenkins-master-eni"
  }
}

# EBS volume for Jenkins Home
resource "aws_ebs_volume" "jenkins_home" {
  availability_zone = aws_subnet.private[0].availability_zone
  size              = var.jenkins_home_volume_size
  encrypted         = true
  type              = "gp3"
  iops              = 3000
  throughput        = 125

  tags = {
    Name = "${var.project_name}-jenkins-home"
  }
}

# EC2 instance for Jenkins Master
resource "aws_instance" "jenkins_master" {
  ami                         = data.aws_ami.amazon_linux_2.id
  instance_type               = var.jenkins_master_instance_type
  iam_instance_profile        = aws_iam_instance_profile.jenkins_master.name
  associate_public_ip_address = false
  monitoring                  = var.enable_monitoring
  user_data                   = jenkins_master_user_data

  root_block_device {
    volume_size           = 20
    volume_type           = "gp3"
    delete_on_termination = true
    encrypted             = true
  }

  network_interface {
    network_interface_id = aws_network_interface.jenkins_master.id
    device_index         = 0
  }

  credit_specification {
    cpu_credits = "unlimited"
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  monitoring = var.enable_monitoring

  tags = {
    Name = "${var.project_name}-jenkins-master"
  }

  depends_on = [aws_nat_gateway.jenkins]
}

# Attach Jenkins home volume
resource "aws_volume_attachment" "jenkins_home" {
  device_name = "/dev/sdf"
  volume_id   = aws_ebs_volume.jenkins_home.id
  instance_id = aws_instance.jenkins_master.id
}

# Associate Elastic IP
resource "aws_eip_association" "jenkins_master" {
  network_interface_id = aws_network_interface.jenkins_master.id
  allocation_id        = aws_eip.jenkins_master.id
}

# EBS Snapshot schedule for backup
resource "aws_dlm_lifecycle_policy" "jenkins_backup" {
  execution_role_arn = aws_iam_role.dlm.arn
  description        = "Jenkins Home Daily Backup"
  state               = "ENABLED"

  policy_details {
    policy_type = "EBS_SNAPSHOT_MANAGEMENT"
    resource_types = ["VOLUME"]

    schedule {
      name = "DailyBackup"

      create_rule {
        interval      = 24
        interval_unit = "HOURS"
        times         = ["02:00"]
      }

      retain_rule {
        count = var.backup_retention_days
      }

      tag_rule {
        key   = "Backup"
        value = "true"
      }
    }

    target_tags = {
      Name = "${var.project_name}-jenkins-home"
    }
  }
}

# IAM role for DLM
resource "aws_iam_role" "dlm" {
  name_prefix = "jenkins-dlm-"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "dlm.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy" "dlm" {
  name_prefix = "jenkins-dlm-"
  role        = aws_iam_role.dlm.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ec2:CreateSnapshot",
          "ec2:CreateTags",
          "ec2:DescribeVolumes",
          "ec2:DescribeSnapshots"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = "ec2:DeleteSnapshot"
        Resource = "*"
      }
    ]
  })
}

# Tag the Jenkins home volume for backup
resource "aws_ec2_tag" "jenkins_home_backup" {
  resource_id = aws_ebs_volume.jenkins_home.id
  key         = "Backup"
  value       = "true"
}

# CloudWatch Alarms
resource "aws_cloudwatch_metric_alarm" "jenkins_master_cpu" {
  alarm_name          = "${var.project_name}-jenkins-cpu-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = "300"
  statistic           = "Average"
  threshold           = "80"
  alarm_description   = "Alert when Jenkins Master CPU exceeds 80%"
  alarm_actions       = var.sns_topic_email != "" ? [aws_sns_topic.jenkins_notifications[0].arn] : []

  dimensions = {
    InstanceId = aws_instance.jenkins_master.id
  }
}

resource "aws_cloudwatch_metric_alarm" "jenkins_master_disk" {
  alarm_name          = "${var.project_name}-jenkins-disk-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "1"
  metric_name         = "DiskSpaceUtilization"
  namespace           = "CWAgent"
  period              = "300"
  statistic           = "Average"
  threshold           = "80"
  alarm_description   = "Alert when Jenkins Master disk exceeds 80%"
  alarm_actions       = var.sns_topic_email != "" ? [aws_sns_topic.jenkins_notifications[0].arn] : []

  dimensions = {
    instance_id = aws_instance.jenkins_master.id
  }
}

# SNS topic for notifications
resource "aws_sns_topic" "jenkins_notifications" {
  count       = var.sns_topic_email != "" ? 1 : 0
  name_prefix = "jenkins-"

  tags = {
    Name = "${var.project_name}-notifications"
  }
}

resource "aws_sns_topic_subscription" "jenkins_notifications" {
  count     = var.sns_topic_email != "" ? 1 : 0
  topic_arn = aws_sns_topic.jenkins_notifications[0].arn
  protocol  = "email"
  endpoint  = var.sns_topic_email
}

# Outputs
output "jenkins_master_public_ip" {
  value       = aws_eip.jenkins_master.public_ip
  description = "Public IP of Jenkins Master"
}

output "jenkins_master_private_ip" {
  value       = aws_instance.jenkins_master.private_ip
  description = "Private IP of Jenkins Master"
}

output "jenkins_master_instance_id" {
  value       = aws_instance.jenkins_master.id
  description = "Instance ID of Jenkins Master"
}

output "jenkins_home_volume_id" {
  value       = aws_ebs_volume.jenkins_home.id
  description = "Volume ID of Jenkins home directory"
}
