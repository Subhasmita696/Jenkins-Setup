#!/bin/bash
set -e

# Jenkins Agent Initialization Script
# This script installs and configures Jenkins agents on Amazon Linux 2

echo "====== Jenkins Agent Initialization Started ======"

# Update system
yum update -y
yum install -y java-11-amazon-corretto-headless git wget curl docker

# Install Docker and start service
systemctl start docker
systemctl enable docker
usermod -a -G docker ec2-user

# Install Docker Compose
curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
chmod +x /usr/local/bin/docker-compose

# Install CloudWatch agent
wget https://s3.amazonaws.com/amazoncloudwatch-agent/${region}/amazon-cloudwatch-agent.rpm
rpm -U ./amazon-cloudwatch-agent.rpm

# Create Jenkins agent user
useradd -m -d /home/jenkins -s /bin/bash jenkins || true
usermod -a -G docker jenkins

# Create agent working directory
mkdir -p /home/jenkins/agent
chown jenkins:jenkins /home/jenkins/agent

# Create CloudWatch config
cat > /opt/aws/amazon-cloudwatch-agent/etc/config.json << 'CWCONFIG'
{
  "logs": {
    "logs_collected": {
      "files": {
        "collect_list": [
          {
            "file_path": "/var/log/jenkins-agent/*.log",
            "log_group_name": "${log_group}",
            "log_stream_name": "{instance_id}-agent"
          }
        ]
      }
    }
  },
  "metrics": {
    "metrics_collected": {
      "cpu": {
        "measurement": [
          {
            "name": "cpu_usage_idle",
            "rename": "CPU_IDLE",
            "unit": "Percent"
          }
        ],
        "metrics_collection_interval": 60
      },
      "disk": {
        "measurement": [
          {
            "name": "used_percent",
            "rename": "DISK_USED",
            "unit": "Percent"
          }
        ],
        "metrics_collection_interval": 60,
        "resources": ["/"]
      },
      "mem": {
        "measurement": [
          {
            "name": "mem_used_percent",
            "rename": "MEM_USED",
            "unit": "Percent"
          }
        ],
        "metrics_collection_interval": 60
      }
    }
  }
}
CWCONFIG

# Create systemd service for Jenkins agent
cat > /etc/systemd/system/jenkins-agent.service << 'AGENTSERVICE'
[Unit]
Description=Jenkins Agent
After=network.target

[Service]
Type=simple
User=jenkins
WorkingDirectory=/home/jenkins/agent
ExecStart=/usr/bin/java -jar /home/jenkins/agent.jar -jnlpUrl http://${jenkins_master_url}:${jenkins_port}/computer/agent1/slave-agent.jnlp -secret @secret.txt -workDir /home/jenkins/agent

Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
AGENTSERVICE

# Start CloudWatch agent
/opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
  -a fetch-config \
  -m ec2 \
  -s \
  -c file:/opt/aws/amazon-cloudwatch-agent/etc/config.json

# Download Jenkins agent JAR (will need to configure in Jenkins UI)
cd /home/jenkins
wget http://${jenkins_master_url}:${jenkins_port}/jnlpJars/agent.jar
chown jenkins:jenkins agent.jar

echo "====== Jenkins Agent Initialization Completed ======"
echo "Agent is ready to connect to Jenkins Master at: ${jenkins_master_url}"
echo "Next steps:"
echo "1. Configure agent in Jenkins UI"
echo "2. Generate and save agent secret"
echo "3. Start Jenkins agent service: systemctl start jenkins-agent"
