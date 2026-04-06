# DEPLOYMENT_GUIDE.md

## Complete Deployment Guide for Enterprise Jenkins on AWS

This guide walks through the entire process of deploying and configuring a production-ready Jenkins environment on AWS.

## Table of Contents

1. [Pre-Deployment Checklist](#pre-deployment-checklist)
2. [Phase 1: Prerequisites](#phase-1-prerequisites)
3. [Phase 2: Infrastructure Setup](#phase-2-infrastructure-setup)
4. [Phase 3: Jenkins Configuration](#phase-3-jenkins-configuration)
5. [Phase 4: Agent Configuration](#phase-4-agent-configuration)
6. [Phase 5: Security Hardening](#phase-5-security-hardening)
7. [Phase 6: Monitoring & Backup](#phase-6-monitoring--backup)
8. [Phase 7: Testing](#phase-7-testing)
9. [Troubleshooting](#troubleshooting)
10. [Maintenance](#maintenance)

---

## Pre-Deployment Checklist

- [ ] AWS Account with appropriate permissions
- [ ] AWS CLI installed and configured
- [ ] Terraform installed (v1.0+)
- [ ] Git installed
- [ ] SSH key pair created in AWS
- [ ] Docker installed (for local testing)
- [ ] SSL certificate (or plan to use self-signed)
- [ ] Slack workspace (for notifications, optional)
- [ ] Email configured for notifications

---

## Phase 1: Prerequisites

### 1.1 Install Required Tools

```bash
# Install Terraform (macOS)
brew install terraform

# Install AWS CLI (macOS)
brew install awscli

# Install Git (macOS)
brew install git

# Verify installations
terraform version
aws --version
git --version
```

### 1.2 Configure AWS Credentials

```bash
# Configure AWS CLI with your credentials
aws configure

# Or use AWS SSO
aws configure sso

# Verify configuration
aws sts get-caller-identity
```

### 1.3 Create SSH Key Pair

```bash
# Create a new key pair in AWS
aws ec2 create-key-pair --key-name jenkins-master --region us-east-1 \
  | jq -r '.KeyMaterial' > ~/.ssh/jenkins-master.pem

chmod 400 ~/.ssh/jenkins-master.pem

# Or import existing public key
aws ec2 import-key-pair --key-name jenkins-master \
  --public-key-material fileb://~/.ssh/id_rsa.pub
```

### 1.4 Prepare SSL Certificate (Optional but Recommended)

```bash
# Use AWS ACM for free SSL certificate
aws acm request-certificate \
  --domain-name jenkins.example.com \
  --validation-method DNS \
  --region us-east-1

# Or use self-signed certificate:
openssl req -new -newkey rsa:2048 -days 365 -nodes \
  -x509 -keyout /tmp/jenkins.key -out /tmp/jenkins.crt \
  -subj "/C=US/ST=State/L=City/O=Org/CN=jenkins.example.com"
```

---

## Phase 2: Infrastructure Setup

### 2.1 Clone/Download Jenkins Setup

```bash
# Clone from repository (if using Git)
git clone <your-repo> Jenkins-Setup
cd Jenkins-Setup

# Or use the provided setup directory
cd Jenkins-Setup
```

### 2.2 Configure Terraform Variables

```bash
# Copy example configuration
cd terraform
cp terraform.tfvars.example terraform.tfvars

# Edit with your values
nano terraform.tfvars
```

**Key variables to update:**

```hcl
aws_region                   = "us-east-1"
environment                  = "production"
jenkins_admin_email          = "your-email@company.com"
organization_name            = "Your Organization"
enable_https                 = true
certificate_arn              = "arn:aws:acm:..." # Get from ACM
sns_topic_email              = "ops-team@company.com"
```

### 2.3 Initialize Terraform

```bash
# Initialize Terraform state
terraform init

# Validate configuration
terraform validate

# Check formatting
terraform fmt -check -recursive .
```

### 2.4 Plan Infrastructure

```bash
# Generate and review plan
terraform plan -out=tfplan

# Review output carefully
terraform show tfplan
```

### 2.5 Deploy Infrastructure

```bash
# Apply the plan
terraform apply tfplan

# Get outputs
terraform output -json

# Save important outputs
terraform output jenkins_master_url > /tmp/jenkins-url.txt
terraform output jenkins_master_public_ip > /tmp/jenkins-ip.txt
```

### 2.6 Verify Deployment

```bash
# Check EC2 instances
aws ec2 describe-instances \
  --filters "Name=tag:Name,values=jenkins-*" \
  --query 'Reservations[].Instances[].[InstanceId,PublicIpAddress,InstanceState.Name]'

# Check security groups
aws ec2 describe-security-groups \
  --filters "Name=group-name,values=jenkins*"

# Check S3 buckets
aws s3 ls | grep jenkins
```

---

## Phase 3: Jenkins Configuration

### 3.1 Wait for Jenkins to Initialize

```bash
# Jenkins initialization takes 5-10 minutes after instance launch

# Get Jenkins Master IP
JENKINS_IP=$(terraform output -raw jenkins_master_public_ip)

# Check Jenkins status
curl http://${JENKINS_IP}:8080/login
# Should return HTML login page

# Get initial admin password
aws ssm get-parameter \
  --name /jenkins/admin-password \
  --with-decryption \
  --query 'Parameter.Value' \
  --output text
```

### 3.2 Initial Unlock

1. Navigate to `http://${JENKINS_IP}:8080`
2. Enter the initial admin password
3. Choose "Install suggested plugins"
4. Wait for plugins to install
5. Create first admin user

### 3.3 Configure System

1. Go to **Manage Jenkins** → **Configure System**
2. Set **System Admin e-mail address**: Use the email from terraform.tfvars
3. Configure **Jenkins URL**: Use the ALB DNS name
4. Configure **SMTP servers (for email)**
5. Set up email notifications

### 3.4 Install Required Plugins

See `jenkins-config/plugins.txt` for the full list.

**Manual installation via UI:**

1. Go to **Manage Jenkins** → **Manage Plugins**
2. Go to **Available Plugins** tab
3. Search for and install:
   - Pipeline
   - Docker Pipeline
   - GitHub Integration
   - AWS CodeBuild / AWS EC2
   - Email Extension
   - Slack Notification
   - AnsiColor
   - Timestamper

4. Restart Jenkins: Go to **Manage Jenkins** → **Restart Jenkins**

### 3.5 Configure Credentials

1. Go to **Manage Jenkins** → **Manage Credentials**
2. Add credentials for:
   - AWS Access Keys (or use IAM roles)
   - GitHub/GitLab SSH keys
   - Docker Registry credentials
   - Slack API tokens
   - Artifact repository credentials

---

## Phase 4: Agent Configuration

### 4.1 Via Jenkins UI (Recommended)

1. **Prepare at least one agent EC2 instance** (deployed via ASG from Terraform)

2. **In Jenkins UI:**
   - Go to **Manage Jenkins** → **Manage Nodes and Clouds**
   - Click **New Node**
   - Name: `agent1`
   - Type: Permanent Agent
   - Configure:
     - Remote root directory: `/home/jenkins/agent`
     - Launch method: Launch agents via SSH
     - Host: Get private IP of agent instance
     - Credentials: Use SSH key from prerequisites

3. **Save and test connection**

### 4.2 Via Configuration as Code

Create `jenkins-config/jenkins.yaml`:

```yaml
jenkins:
  slaveAgentPort: 50000

nodeCredentialProvider:
  providers:
    - aws:
        id: "aws-credentials"
        accessKey: "${AWS_ACCESS_KEY}"
        secretKey: "${AWS_SECRET_KEY}"
```

### 4.3 Verify Agent Connection

```bash
# Check agent status in Jenkins UI
# Should show "Agent is online"

# Or check via CLI
curl -X GET http://jenkins-master:8080/computer/agent1/api/json
```

---

## Phase 5: Security Hardening

### 5.1 Enable Security Realm

1. Go to **Manage Jenkins** → **Configure Global Security**
2. Enable **CSRF Protection**
3. Set **Authorization Strategy** → **Role-based Strategy**
4. Configure LDAP/Active Directory if available

### 5.2 Configure Firewall

```bash
# Restrict SSH access to specific IPs
aws ec2 authorize-security-group-ingress \
  --group-id sg-xxxxxxxxx \
  --protocol tcp \
  --port 22 \
  --cidr YOUR_IP/32 \
  --region us-east-1

# Verify ingress rules
aws ec2 describe-security-groups \
  --group-ids sg-xxxxxxxxx \
  --region us-east-1
```

### 5.3 Secrets Management

Use AWS Secrets Manager:

```bash
# Store GitHub token
aws secretsmanager create-secret \
  --name jenkins/github-token \
  --secret-string "${GITHUB_TOKEN}" \
  --region us-east-1

# Store Docker credentials
aws secretsmanager create-secret \
  --name jenkins/docker-credentials \
  --secret-string '{"username":"user","password":"pass"}' \
  --region us-east-1
```

### 5.4 Regular Updates

```bash
# Update Jenkins
# Go to Manage Jenkins → About Jenkins → Check for updates
# Or via CLI:
ssh -i ~/.ssh/jenkins-master.pem ec2-user@${JENKINS_IP} \
  "sudo systemctl stop jenkins && \
   sudo yum update -y jenkins && \
   sudo systemctl start jenkins"
```

---

## Phase 6: Monitoring & Backup

### 6.1 CloudWatch Integration

Monitoring is automatically enabled. View metrics:

```bash
# View CPU utilization
aws cloudwatch get-metric-statistics \
  --namespace AWS/EC2 \
  --metric-name CPUUtilization \
  --dimensions Name=InstanceId,Value=i-xxxxxxxxx \
  --start-time $(date -u -d '24 hours ago') \
  --end-time $(date -u) \
  --period 300 \
  --statistics Average
```

### 6.2 Set Up Backups

```bash
# Backup Jenkins home directory
cd /path/to/Jenkins-Setup/scripts

# Manual backup
./backup.sh s3://your-bucket us-east-1

# Setup automated backup
# Add to crontab:
crontab -e
# Add: 0 2 * * * /path/to/scripts/backup.sh s3://your-bucket us-east-1
```

### 6.3 Verify Backups

```bash
# List backups in S3
aws s3 ls s3://your-bucket/backups/jenkins-home/ --recursive

# Test restore (on test instance)
./restore.sh s3://your-bucket/backups/jenkins-home/latest.tar.gz
```

---

## Phase 7: Testing

### 7.1 Create Test Pipeline

1. New Item → Pipeline
2. Name: `test-pipeline`
3. Definition: Pipeline script
4. Script:
```groovy
pipeline {
    agent {
        label 'agent1'
    }
    stages {
        stage('Test') {
            steps {
                echo "Pipeline working!"
                sh 'java -version'
                sh 'docker version'
                sh 'terraform version'
            }
        }
    }
}
```
5. Build and verify

### 7.2 Test Email/Slack Notifications

Create a test job with notifications and trigger a build.

### 7.3 Test Agent Connectivity

Build a job on each agent to verify connectivity.

---

## Troubleshooting

### Jenkins Won't Start

```bash
# SSH into the instance
ssh -i ~/.ssh/jenkins-master.pem ec2-user@${JENKINS_IP}

# Check logs
sudo tail -f /var/log/jenkins/jenkins.log

# Check disk space
df -h

# Check memory
free -m

# Restart Jenkins
sudo systemctl restart jenkins
```

### Agents Not Connecting

```bash
# Check agent logs
# In Jenkins: Manage Nodes → agent1 → System Log

# Check network connectivity
nc -zv agent-private-ip 50000

# Check security group allows port 50000
aws ec2 describe-security-groups --group-ids sg-xxxx
```

### Slow Performance

```bash
# Check CloudWatch metrics
# Increase instance size in terraform.tfvars
# Increase agent count in desired_agent_count
# Increase Jenkins heap size:
# Edit /etc/sysconfig/jenkins and modify JENKINS_JAVA_OPTIONS
```

---

## Maintenance

### Weekly
- [ ] Review Jenkins logs for errors
- [ ] Check agent connectivity
- [ ] Monitor disk usage and cleanup old builds

### Monthly
- [ ] Review security updates
- [ ] Update Jenkins plugins
- [ ] Review backup integrity
- [ ] Check cost optimization

### Quarterly
- [ ] Perform disaster recovery drill
- [ ] Review and update security policies
- [ ] Capacity planning
- [ ] Performance optimization

---

## Cost Optimization

### Reduce Costs

```bash
# Use spot instances for agents
# Edit terraform.tfvars:
enable_spot_instances = true

# Reduce agent count when not needed
# Edit terraform.tfvars:
desired_agent_count = 1

# Use smaller instance types for agents
jenkins_agent_instance_type = "t3.small"
```

### Destroy Unused Infrastructure

```bash
# When finished with development:
cd terraform
terraform destroy
```

---

## Next Steps

1. ✅ Infrastructure deployed
2. ✅ Jenkins configured
3. ✅ Agents connected
4. Create CI/CD pipelines (see examples/)
5. Integrate with Git repositories
6. Setup artifact repository
7. Configure automated deployments
8. Implement backup schedule
9. Document custom configurations
10. Train team on Jenkins

---

## Support & Resources

- Jenkins Official: https://jenkins.io/
- AWS EC2 Documentation: https://docs.aws.amazon.com/ec2/
- Terraform AWS Provider: https://registry.terraform.io/providers/hashicorp/aws/latest
- Jenkins Plugin Manager: https://plugins.jenkins.io/

---

## Appendix: Deployment Architecture

```
┌─────────────────────────────────────────────────────┐
│                    Internet                          │
└──────────────────────┬──────────────────────────────┘
                       │
         ┌─────────────▼─────────────┐
         │ Application Load Balancer │
         │     (HTTPS: 443/80)       │
         └─────────────┬─────────────┘
                       │
        ┌──────────────┴──────────────┐
        │                             │
   ┌────▼──────┐            ┌────────▼────┐
   │  Jenkins  │            │   Jenkins   │
   │  Master   │            │   Agents    │
   │ (t3.large)│            │(ASG: 1-10) │
   └────┬──────┘            └────────┬────┘
        │                            │
        │                            │
   ┌────▼───────────────────────────▼────┐
   │  VPC Private Subnets (Multi-AZ)     │
   └────────────────────────────────────┘
        │
        ├─► EBS Volumes (Jenkins Home)
        ├─► S3 (Artifacts & Backups)
        ├─► CloudWatch (Monitoring)
        └─► SNS (Alerts)
```

---

**Last Updated**: 2024
**Version**: 1.0
**Status**: Production Ready
