# Quick Start - 5 Steps

Quick deployment guide for Jenkins on AWS.

## Prerequisites (2 minutes)

```bash
# Install required tools
brew install terraform aws-cli git

# Configure AWS
aws configure

# Create SSH key
aws ec2 create-key-pair --key-name jenkins-master --region us-east-1 \
  | jq -r '.KeyMaterial' > ~/.ssh/jenkins-master.pem
chmod 400 ~/.ssh/jenkins-master.pem
```

## Step 1: Configure Variables (3 minutes)

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars

# Edit terraform.tfvars with your values:
# - aws_region
# - jenkins_admin_email
# - organization_name
# - certificate_arn (if HTTPS enabled)

nano terraform.tfvars
```

## Step 2: Deploy Infrastructure (10 minutes)

```bash
# Initialize Terraform
terraform init

# Review plan
terraform plan

# Deploy
terraform apply

# Note the outputs
terraform output -json
```

## Step 3: Access Jenkins (5 minutes)

```bash
# Wait 5-10 minutes for Jenkins to initialize

# Get Jenkins URL
JENKINS_URL=$(terraform output -raw jenkins_master_url)

# Get admin password
aws ssm get-parameter \
  --name /jenkins/admin-password \
  --with-decryption \
  --query 'Parameter.Value' --output text

# Open in browser: $JENKINS_URL
# Login with admin / <password>
```

## Step 4: Configure Jenkins (15 minutes)

1. Install suggested plugins (automatic on first login)
2. Create admin user account
3. Go to **Manage Jenkins** → **Configure System**
4. Install required plugins: Pipeline, Docker, GitHub, Email
5. Configure email/Slack notifications
6. Add credentials for Git, Docker, AWS

## Step 5: Create Pipeline (5 minutes)

1. New Item → Pipeline
2. Choose example from `examples/` directory
3. Configure Git repository
4. Run build
5. Monitor in CloudWatch

## Useful Commands

```bash
# View outputs
terraform output -json

# SSH to Jenkins Master
ssh -i ~/.ssh/jenkins-master.pem ec2-user@<public-ip>

# View Jenkins logs
aws logs tail /aws/jenkins/jenkins-org --follow

# Backup Jenkins
./scripts/backup.sh s3://your-bucket us-east-1

# Destroy infrastructure
terraform destroy
```

## Next: Full Documentation

See `DEPLOYMENT_GUIDE.md` for comprehensive instructions.

**Time to production: ~30 minutes**
