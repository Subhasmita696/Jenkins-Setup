# Enterprise Jenkins Setup on AWS

## Overview
This is a production-ready Jenkins setup for enterprise/organization-level deployment on AWS. It includes infrastructure as code, high availability, security best practices, and CI/CD automation.

## Architecture Highlights
- **High Availability**: Multi-AZ setup with Auto Scaling
- **Security**: VPC, Security Groups, IAM Roles, SSL/TLS
- **Scalability**: Jenkins Master + Agent Nodes
- **Backup**: Automated daily backups to S3
- **Monitoring**: CloudWatch integration with alarms
- **Infrastructure as Code**: Terraform for reproducible infrastructure
- **Containerized**: Docker support for Jenkins agents

## Directory Structure
```
Jenkins-Setup/
├── terraform/           # IaC for AWS infrastructure
├── jenkins-config/      # Jenkins configuration files
├── docker/              # Docker images for agents
├── scripts/             # Helper scripts
├── examples/            # Example Jenkinsfiles & pipelines
└── README.md           # This file
```

## Quick Start

### Prerequisites
- AWS Account with appropriate permissions
- Terraform >= 1.0
- AWS CLI configured
- SSH key pair in AWS

### 1. Configure Variables
```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your values
```

### 2. Deploy Infrastructure
```bash
terraform init
terraform plan
terraform apply
```

### 3. Access Jenkins
```bash
# Get the Jenkins Master URL
terraform output jenkins_master_url
# Get the admin password
terraform output jenkins_admin_password
```

### 4. Initial Configuration
See `jenkins-config/README.md` for detailed setup steps

## Key Components

### 1. **Jenkins Master (Manager)**
- EC2 t3.large instance
- 30GB EBS volume with snapshots
- CloudWatch monitoring
- Auto-recovery enabled

### 2. **Jenkins Agents**
- Auto Scaling Group (min: 1, max: 10)
- Docker-based agents
- Dynamic provisioning via EC2 plugin
- Cost-optimized with spot instances option

### 3. **Networking**
- Custom VPC with public/private subnets
- Application Load Balancer (ALB)
- Route53 DNS (optional)
- VPC endpoints for AWS services

### 4. **Storage**
- S3 bucket for artifacts and backups
- EBS snapshots for disaster recovery
- CloudFront for artifact distribution

### 5. **Security**
- IAM roles with least privilege
- KMS encryption for S3
- Secrets Manager for credentials
- VPC security groups
- SSL/TLS certificates (ACM)

## Configuration Management

### Jenkins Plugins
- Pipeline
- Kubernetes
- AWS CodeBuild Integration
- Docker
- GitHub/GitLab Integration
- Email Extension
- AnsiColor
- JUnit Plugin
- Slack Notification
- LDAP/Active Directory

### Credentials Management
- Use AWS Secrets Manager
- Jenkins Credentials Store with encryption
- IAM roles for EC2 instances (no hardcoded keys)

## Monitoring & Logging

### CloudWatch Metrics
- Jenkins Master CPU, Memory, Disk
- Agent autoscaling metrics
- Application Load Balancer metrics
- S3 bucket metrics

### Logs
- Jenkins logs to CloudWatch Logs
- ALB access logs to S3
- VPC Flow Logs for network analysis

## Disaster Recovery

### Backup Strategy
- Daily EBS snapshots
- Jenkins home directory backed up to S3
- RDS backup for database (if using)
- Retention: 30 days

### Recovery Procedure
1. Restore from snapshot
2. Restore Jenkins configuration
3. Verify credentials in Secrets Manager
4. Run system tests

## CI/CD Pipeline Examples
See `examples/` directory for:
- Basic Java/Maven pipeline
- Docker build and push
- Terraform deployment
- Multi-stage deployment
- Blue/Green deployment

## Best Practices Implemented

✅ Infrastructure as Code (Terraform)
✅ Automated backups and recovery
✅ High availability and auto-scaling
✅ Security: encryption, IAM, VPC isolation
✅ Monitoring and alerting
✅ Cost optimization (spot instances, right-sizing)
✅ Git-based pipeline definitions
✅ Immutable infrastructure (AMI-based)
✅ Blue/Green deployments
✅ Automated testing in pipelines

## Costs Estimation

### Monthly (approximate)
- Jenkins Master (t3.large): $50
- Agent ASG (2x t3.medium avg): $40
- Load Balancer: $20
- Data transfer: $10
- Storage (S3, EBS): $15
- **Total: ~$135/month** (varies by usage)

Use `terraform destroy` to stop incurring costs when not in use.

## Troubleshooting

### Jenkins won't start
- Check EC2 instance logs: `/var/log/jenkins/jenkins.log`
- Verify disk space: `df -h`
- Check memory: `free -m`

### Agents not connecting
- Verify security groups allow port 50000
- Check CloudWatch logs for connection errors
- Verify IAM role permissions

### Backups not working
- Check S3 bucket permissions
- Verify cron job is running
- Check CloudWatch Events for backup schedule

## Maintenance

### Weekly
- Monitor Jenkins logs for errors
- Check agent connectivity
- Review job performance

### Monthly
- Review security groups and IAM policies
- Check backup integrity
- Update Jenkins and plugins
- Review costs and optimize

### Quarterly
- Load testing
- Disaster recovery drill
- Security audit
- Capacity planning

## Advanced Features

### Optional Enhancements
- [x] CloudFront CDN for artifacts
- [x] RDS for external database
- [x] ElastiCache for caching
- [x] SNS for notifications
- [x] AWS CodeBuild integration
- [x] AWS CodeDeploy integration
- [x] Lambda for automation
- [x] Container Registry integration

## Support & Documentation
- Jenkins Official: https://jenkins.io/
- AWS Jenkins Plugin: https://plugins.jenkins.io/aws-codecommit-trigger/
- Terraform AWS Provider: https://registry.terraform.io/providers/hashicorp/aws/latest

## License
This is for reference and educational purposes. Adapt to your organization's needs.
