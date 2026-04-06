#!/bin/bash
set -e

# Quick Start Guide for Jenkins Setup on AWS
# This script helps with initial setup and configuration

echo "╔══════════════════════════════════════════╗"
echo "║  Jenkins Enterprise AWS Setup - Quick Start ║"
echo "╚══════════════════════════════════════════╝"
echo ""

# Step 1: Validate Prerequisites
echo "Step 1: Validating Prerequisites..."
echo "=================================="

MISSING_TOOLS=()

if ! command -v terraform &> /dev/null; then
    MISSING_TOOLS+=("terraform")
fi

if ! command -v aws &> /dev/null; then
    MISSING_TOOLS+=("aws-cli")
fi

if ! command -v git &> /dev/null; then
    MISSING_TOOLS+=("git")
fi

if [ ${#MISSING_TOOLS[@]} -gt 0 ]; then
    echo "❌ Missing required tools: ${MISSING_TOOLS[@]}"
    echo ""
    echo "Installation instructions:"
    echo "  Terraform: https://www.terraform.io/downloads.html"
    echo "  AWS CLI: https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html"
    echo "  Git: https://git-scm.com/downloads"
    exit 1
fi

echo "✅ All prerequisites installed"
echo ""

# Step 2: Configure AWS
echo "Step 2: Configuring AWS..."
echo "=========================="

if [ -z "$AWS_PROFILE" ]; then
    echo "📝 AWS Profile not set. Using default."
    read -p "Enter AWS Profile name (or press Enter for 'default'): " AWS_PROFILE
    AWS_PROFILE=${AWS_PROFILE:-default}
fi

echo "Using AWS Profile: $AWS_PROFILE"

if ! aws sts get-caller-identity --profile "$AWS_PROFILE" &> /dev/null; then
    echo "❌ AWS credentials not configured for profile '$AWS_PROFILE'"
    echo "Run: aws configure --profile $AWS_PROFILE"
    exit 1
fi

ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text --profile "$AWS_PROFILE")
echo "✅ AWS Account: $ACCOUNT_ID"
echo ""

# Step 3: Setup Terraform Variables
echo "Step 3: Setting up Terraform Variables..."
echo "=========================================="

cd terraform

if [ -f "terraform.tfvars" ]; then
    echo "⚠️  terraform.tfvars already exists"
    read -p "Do you want to reconfigure? (y/n): " RECONFIGURE
    if [ "$RECONFIGURE" != "y" ]; then
        echo "Skipping configuration"
    else
        cp terraform.tfvars.example terraform.tfvars
    fi
else
    echo "Creating terraform.tfvars..."
    cp terraform.tfvars.example terraform.tfvars
fi

# Auto-fill some variables
read -p "Enter Jenkins Admin Email: " ADMIN_EMAIL
read -p "Enter AWS Region (default: us-east-1): " AWS_REGION
AWS_REGION=${AWS_REGION:-us-east-1}
read -p "Enter Organization Name: " ORG_NAME

# Update tfvars
sed -i "s/jenkins-admin@example.com/$ADMIN_EMAIL/g" terraform.tfvars
sed -i "s/us-east-1/$AWS_REGION/g" terraform.tfvars
sed -i "s/ACME Corporation/$ORG_NAME/g" terraform.tfvars

echo "✅ Terraform variables configured"
echo ""

# Step 4: Initialize Terraform
echo "Step 4: Initializing Terraform..."
echo "=================================="

terraform init

echo "✅ Terraform initialized"
echo ""

# Step 5: Review and Plan
echo "Step 5: Reviewing Terraform Plan..."
echo "===================================="

echo ""
echo "Running 'terraform plan'..."
terraform plan -out=tfplan

echo ""
read -p "Review the plan above. Ready to deploy? (yes/no): " CONFIRM

if [ "$CONFIRM" != "yes" ]; then
    echo "❌ Deployment cancelled"
    rm -f tfplan
    exit 0
fi

echo ""

# Step 6: Deploy Infrastructure
echo "Step 6: Deploying Infrastructure..."
echo "===================================="

terraform apply tfplan

echo "✅ Infrastructure deployment complete!"
echo ""

# Step 7: Display Outputs
echo "Step 7: Deployment Information"
echo "==============================="

echo ""
echo "Jenkins Master Details:"
terraform output -json | jq '.jenkins_master_public_ip'
terraform output -json | jq '.jenkins_master_private_ip'

echo ""
echo "Next Steps:"
echo "==========="
echo ""
echo "1. Wait 5-10 minutes for Jenkins to initialize"
echo ""
echo "2. Get Jenkins Master URL:"
echo "   terraform output jenkins_master_url"
echo ""
echo "3. Get Admin Password:"
echo "   terraform output jenkins_admin_password"
echo ""
echo "4. Access Jenkins in your browser:"
JENKINS_URL=$(terraform output -raw jenkins_master_url 2>/dev/null || echo "https://your-alb-dns/")
echo "   $JENKINS_URL"
echo ""
echo "5. Login with username 'admin' and the password from step 3"
echo ""
echo "6. Configure Jenkins (see jenkins-config/README.md):"
echo "   - Install required plugins"
echo "   - Configure system settings"
echo "   - Add credentials"
echo "   - Configure agents"
echo ""
echo "7. Create your first pipeline job:"
echo "   - Use examples from examples/ directory"
echo "   - Customize for your needs"
echo ""
echo "Useful Commands:"
echo "==============="
echo ""
echo "View all infrastructure outputs:"
echo "  terraform output -json"
echo ""
echo "SSH into Jenkins Master:"
echo "  aws ec2 describe-instances --filters name=tag:Name,values=jenkins-org-jenkins-master \\"
echo "    --query 'Reservations[0].Instances[0].PublicIpAddress' --output text | xargs ssh -i <your-key.pem> ec2-user@"
echo ""
echo "View Jenkins logs:"
echo "  aws logs tail /aws/jenkins/jenkins-org --follow"
echo ""
echo "Backup Jenkins:"
echo "  ./scripts/backup.sh s3://your-bucket dev"
echo ""
echo "Destroy all infrastructure (when done):"
echo "  terraform destroy"
echo ""
echo "Documentation:"
echo "=============="
echo "- Main README: ../README.md"
echo "- Jenkins Config: ../jenkins-config/README.md"
echo "- Example Pipelines: ../examples/README.md"
echo ""

rm -f tfplan
cd ..

echo "✅ Quick Start Complete!"
echo ""
echo "Questions? Check the documentation or visit jenkins.io"
