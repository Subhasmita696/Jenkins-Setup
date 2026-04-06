# Jenkins Configuration Guide

## Initial Setup After Deployment

### 1. Access Jenkins

Once Terraform deployment is complete:

```bash
# Get Jenkins URL and initial password
terraform output jenkins_master_url
terraform output jenkins_admin_password
```

Visit the URL in your browser and login with username `admin` and the provided password.

### 2. Configure Global Security

1. Go to **Manage Jenkins** → **Configure Global Security**
2. Enable **CSRF Protection**
3. Configure **Authorization Strategy** → **Role-based Strategy**
4. Set up **Script Approval** if needed

### 3. Configure Jenkins System

1. Go to **Manage Jenkins** → **Configure System**
2. Set **System Admin Email**: Use the email from `jenkins_admin_email` variable
3. Configure **Extended Email Notification**:
   - SMTP Server: `smtp.gmail.com` (or your email provider)
   - SMTP Port: `587`
   - Use SMTP Authentication
4. Configure **JUnit Publisher** for test results

### 4. Install Required Plugins

Go to **Manage Jenkins** → **Manage Plugins** and install:

**Pipeline Plugins:**
- Pipeline
- Declarative Pipeline
- Pipeline: API
- Pipeline: Shared Groovy Libraries

**Integration Plugins:**
- GitHub Integration
- GitLab Integration
- Bitbucket Integration
- AWS CodeBuild
- Docker Pipeline
- Kubernetes

**Utility Plugins:**
- AnsiColor
- Email Extension
- Slack Notification
- Timestamper
- Log Parser

**Build Plugins:**
- Maven Integration
- Gradle
- NodeJS
- Go
- Python

**Infrastructure Plugins:**
- Terraform
- Ansible
- CloudFormation
- AWS EC2

### 5. Configure Jenkins Credentials

Store sensitive data in Jenkins:

1. Go to **Manage Jenkins** → **Manage Credentials** → **System** → **Global credentials**

2. Add credentials for:
   - **GitHub/GitLab SSH Keys**
   - **Docker Registry** (if using Docker)
   - **AWS Access Keys** (better: use IAM roles)
   - **Artifact Repository** (Nexus, Artifactory, etc.)
   - **Slack Token** (for notifications)

### 6. Configure Jenkins Agents

#### Via Jenkins UI (Recommended)

1. Go to **Manage Jenkins** → **Manage Nodes and Clouds**
2. Click **New Node**
3. Configure:
   - **Node name**: `agent1`
   - **Type**: Permanent Agent
   - **Remote root directory**: `/home/jenkins/agent`
   - **Launch method**: Launch agents via SSH
   - **Host**: Agent private IP or hostname
   - **Credentials**: Use SSH key pair
4. Click **Save**

#### Via Jenkins Configuration as Code (JCasC)

Create `jenkins-config.yaml`:

```yaml
jenkins:
  remotingSecurity:
    enabled: true
  slaveAgentPort: 50000
  
unclassified:
  location:
    url: "https://jenkins.example.com/"

credentials:
  system:
    domainCredentials:
      - credentials:
          - ssh:
              id: "agent-ssh-key"
              description: "SSH key for agents"
              username: "jenkins"
              privateKeySource:
                directEntry:
                  privateKey: |
                    ${JENKINS_SSH_KEY}

nodeCredentialProvider:
  providers:
    - aws:
        id: "aws-credentials"
        description: "AWS credentials"
        accessKey: "${AWS_ACCESS_KEY}"
        secretKey: "${AWS_SECRET_KEY}"
```

### 7. Configure System Properties

Add to Jenkins Java Arguments (updateable from Web UI):

```
-Dhudson.model.Hudson.logStartupPerformance=true
-Dcom.sun.jndi.ldap.connect.pool=false
-Dcom.sun.jndi.ldap.connect.pool.timeout=300000
-Dorg.jenkinsci.plugins.matrixauth.inheritance.InheritParentStrategy=true
```

### 8. Backup Configuration

Jenkins Configuration Backup plugin or manual:

```bash
# Backup jenkins home
tar czf jenkins-home-$(date +%Y%m%d).tar.gz \
  --exclude=workspace \
  --exclude=.m2 \
  -C /var/lib/jenkins .
```

### 9. Email Configuration

For Gmail (with App Password):

```
SMTP Server: smtp.gmail.com
SMTP Port: 587
Authentication: Yes
Username: your-email@gmail.com
Password: Your Gmail App Password
Use TLS: Yes
Charset: UTF-8
```

### 10. Configuration as Code (JCasC)

Place `jenkins.yaml` in `/var/lib/jenkins` for managing configuration via code.

## Plugins Configuration File

See `plugins.txt` for detailed plugin list and versions.

## Best Practices

✅ Always backup Jenkins home directory
✅ Use environments variables for sensitive data
✅ Configure RBAC (Role-Based Access Control)
✅ Enable CSRF protection
✅ Use SSH keys instead of passwords
✅ Run Jenkins behind a reverse proxy
✅ Regular security updates
✅ Monitor Jenkins logs
✅ Use declarative pipelines
✅ Backup Jenkins data to S3

## Troubleshooting

### Jenkins slow to start
- Check memory allocation in `/etc/sysconfig/jenkins`
- Look at `/var/log/jenkins/jenkins.log`

### Agents not connecting
- Verify network connectivity
- Check security groups allow port 50000
- Review agent logs in Jenkins UI

### Plugin compatibility issues
- Check Jenkins version compatibility
- Review plugin changelog before updating
- Test in staging first

## Disaster Recovery

### Restore from Backup

```bash
# Stop Jenkins
systemctl stop jenkins

# Restore backup
cd /var/lib/jenkins
tar xzf jenkins-home-backup.tar.gz

# Restore permissions
chown -R jenkins:jenkins .

# Start Jenkins
systemctl start jenkins
```

### Create AMI for Disaster Recovery

```bash
# After full configuration, create AMI
aws ec2 create-image \
  --instance-id i-xxxxxxxxx \
  --name "jenkins-master-configured" \
  --description "Configured Jenkins Master"
```

## Monitoring with CloudWatch

Configured metrics:
- CPU Utilization
- Memory Usage
- Disk Space
- Jenkins Logs

Configured alarms:
- High CPU (>80%)
- High Disk Usage (>80%)
- Unhealthy ALB targets

Access CloudWatch Dashboard:
```
https://console.aws.amazon.com/cloudwatch/home?region=us-east-1
```

## Next Steps

1. Create Pipeline jobs
2. Configure GitOps integration
3. Setup artifact repository
4. Configure notifications
5. Create backup schedule
6. Implement RBAC policies
7. Setup monitoring dashboard
