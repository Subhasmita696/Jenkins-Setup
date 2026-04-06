# Example Jenkinsfiles Index

This directory contains production-ready Jenkinsfile examples for various scenarios.

## Available Examples

### 1. **Jenkinsfile.maven**
**Purpose**: Java/Maven application CI/CD pipeline
**Features**:
- Maven build and test execution
- SonarQube code quality analysis
- Docker image building
- Security vulnerability scanning
- ECR push
- ECS deployment
- Multi-environment support (dev/staging/production)
- Slack notifications

**Use Cases**:
- Java Spring Boot applications
- Maven-based projects
- Enterprise Java applications

**Key Stages**:
- Checkout → Build → Code Quality → Security → Docker → Deploy → Smoke Tests

---

### 2. **Jenkinsfile.docker**
**Purpose**: Docker image build and deployment pipeline
**Features**:
- Docker image build with metadata
- Push to ECR
- Trivy security scanning
- Container structure testing
- ECS service deployment
- Auto-scaling support
- Smoke testing
- Image cleanup

**Use Cases**:
- Docker containerized applications
- Microservices
- Container-based deployments
- Any application with Dockerfile

**Key Stages**:
- Build → Security Scan → Push ECR → Deploy ECS → Test

---

### 3. **Jenkinsfile.terraform**
**Purpose**: Infrastructure as Code deployment and management
**Features**:
- Terraform validation and formatting
- Infrastructure planning and applying
- TFLint security/style checks
- Checkov compliance scanning
- State management
- Multi-environment support
- Approval gates
- Plan review and analysis

**Use Cases**:
- AWS infrastructure provisioning
- Terraform-based deployments
- Infrastructure updates and changes
- Environment management

**Key Stages**:
- Checkout → Validate → Plan → Security Scan → Review → Apply/Destroy

---

### 4. **Jenkinsfile.bluegreen**
**Purpose**: Blue/Green deployment for zero-downtime updates
**Features**:
- Dual environment management (blue/green)
- Progressive deployment
- Health checks
- Smoke testing
- Performance testing
- Traffic switching
- Automatic rollback on failure
- Cleanup of old environment

**Use Cases**:
- Production deployments requiring zero downtime
- Critical applications
- High-availability scenarios
- Microservices updates

**Key Stages**:
- Pre-Deploy → Deploy Inactive → Health Checks → Smoke Tests → Performance Tests → Approval → Switch → Validation

---

## How to Use

### 1. Copy to Your Repository
```bash
# Copy the appropriate Jenkinsfile to your repository root
cp examples/Jenkinsfile.maven ./Jenkinsfile

# Or for a specific branch
cp examples/Jenkinsfile.docker ./Jenkinsfile.docker
```

### 2. Create Jenkins Job
1. Go to Jenkins Dashboard
2. Click "New Item"
3. Choose "Pipeline"
4. Configure:
   - Name: Your project name
   - Pipeline script from SCM (Git)
   - Repository URL: Your Git repo
   - Branch: main/develop
   - Script Path: Jenkinsfile

### 3. Customize Variables
Edit the `environment` section for your needs:
- AWS region and account
- Application name
- Docker registry
- Slack channel
- Email addresses

### 4. Set Up Credentials
Jenkinsfiles reference credentials via Jenkins. Create them first:
1. Manage Jenkins → Manage Credentials
2. Create credentials for:
   - AWS account ID
   - Docker registry credentials
   - Slack tokens
   - GitHub/GitLab tokens

### 5. Run Pipeline
1. Click "Build Now"
2. Check console output
3. Approve manual steps if needed

---

## Common Customizations

### Change Environment Variables
```groovy
environment {
    APP_NAME = 'your-app'
    AWS_REGION = 'eu-west-1'  // Change region
    SLACK_CHANNEL = '#your-channel'
}
```

### Add Custom Stages
```groovy
stage('Custom Stage') {
    steps {
        sh 'your-custom-command'
    }
}
```

### Modify Conditions
```groovy
when {
    branch 'develop'  // Only run on develop
}
```

### Add Notifications
```groovy
post {
    always {
        emailext(
            subject: 'Build ${BUILD_NUMBER}',
            body: '${BUILD_LOG}',
            to: 'team@example.com'
        )
    }
}
```

---

## Prerequisites for Each Jenkinsfile

### Jenkinsfile.maven
- Maven installed on agent
- Java 11+ installed
- Docker installed (for image building)
- AWS CLI configured

### Jenkinsfile.docker
- Docker installed and running
- Docker Compose (optional)
- AWS CLI configured
- ECR repository created

### Jenkinsfile.terraform
- Terraform installed
- AWS CLI configured
- Terraform backend configured (S3)
- `.tfvars` file for each environment

### Jenkinsfile.bluegreen
- AWS ECS or similar service
- Two target groups (blue and green)
- Load balancer configured
- Application health endpoints

---

## Troubleshooting

### Build Fails on First Stage
- Check agent connectivity
- Verify Jenkins agent has required tools
- Check CloudWatch logs

### Deployment Fails
- Verify AWS credentials and permissions
- Check IAM roles attached to instances
- Review CloudWatch logs

### Tests Fail
- Run tests locally first
- Check test dependencies
- Review test output in Jenkins

### Notifications Not Sent
- Verify Slack/Email credentials configured
- Check channel names
- Review Jenkins logs

---

## Best Practices

✅ Always test on a lower environment first
✅ Use security scanning in all pipelines
✅ Implement approval gates for production
✅ Keep credentials in Jenkins vault
✅ Monitor pipeline execution
✅ Document custom modifications
✅ Version control your Jenkinsfiles
✅ Use health checks and validation
✅ Implement rollback strategies
✅ Monitor logs and metrics

---

## Additional Resources

- [Jenkins Documentation](https://jenkins.io/doc/)
- [Declarative Pipeline Syntax](https://jenkins.io/doc/book/pipeline/syntax/)
- [AWS CLI Reference](https://docs.aws.amazon.com/cli/latest/reference/)
- [Terraform Best Practices](https://www.terraform.io/docs/cloud/guides/recommended-practices.html)
- [Docker Best Practices](https://docs.docker.com/develop/dev-best-practices/)
