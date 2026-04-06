#!/bin/bash
set -e

# Jenkins Setup Script
# This script automates the deployment of Jenkins on AWS using Terraform

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
TERRAFORM_DIR="$SCRIPT_DIR/../terraform"

echo "====== Jenkins AWS Deployment Script ======"
echo ""

# Check prerequisites
echo "Checking prerequisites..."

if ! command -v terraform &> /dev/null; then
    echo "❌ Terraform is not installed. Please install Terraform first."
    exit 1
fi

if ! command -v aws &> /dev/null; then
    echo "❌ AWS CLI is not installed. Please install AWS CLI first."
    exit 1
fi

echo "✅ Prerequisites met"
echo ""

# Validate AWS credentials
echo "Validating AWS credentials..."
if ! aws sts get-caller-identity &> /dev/null; then
    echo "❌ AWS credentials not configured. Please run 'aws configure'"
    exit 1
fi
echo "✅ AWS credentials valid"
echo ""

# Prepare Terraform
echo "Preparing Terraform..."
cd "$TERRAFORM_DIR"

if [ ! -f "terraform.tfvars" ]; then
    echo "Creating terraform.tfvars from template..."
    cp terraform.tfvars.example terraform.tfvars
    echo "⚠️  Please edit terraform.tfvars with your configuration"
    read -p "Press Enter when terraform.tfvars is ready..."
fi

echo "Initializing Terraform..."
terraform init

echo ""
echo "====== Terraform Plan ======"
terraform plan

echo ""
read -p "Do you want to deploy? (yes/no): " confirm
if [ "$confirm" != "yes" ]; then
    echo "Deployment cancelled."
    exit 0
fi

echo ""
echo "====== Deploying Infrastructure ======"
terraform apply -auto-approve

echo ""
echo "====== Deployment Complete ======"
echo ""
echo "Terraform Outputs:"
terraform output -json | jq '.' || terraform output

echo ""
echo "Next Steps:"
echo "1. Wait 5-10 minutes for Jenkins to fully initialize"
echo "2. Get Jenkins Master URL:     terraform output jenkins_master_url"
echo "3. Get Admin Password:          terraform output jenkins_admin_password"
echo "4. Access Jenkins and login"
echo "5. Configure Jenkins per documentation in jenkins-config/README.md"
echo ""
echo "To destroy infrastructure: cd $TERRAFORM_DIR && terraform destroy"
