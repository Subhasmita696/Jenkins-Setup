#!/bin/bash
set -e

# Jenkins Master Initialization Script
# This script installs and configures Jenkins on Amazon Linux 2

echo "====== Jenkins Master Initialization Started ======"

# Update system
yum update -y
yum install -y java-11-amazon-corretto-headless git wget curl

# Install Jenkins
wget -O /etc/yum.repos.d/jenkins.repo https://pkg.jenkins.io/redhat-stable/jenkins.repo
rpm --import https://pkg.jenkins.io/redhat-stable/jenkins.io.key
yum install -y jenkins-${jenkins_version}

# Format and mount Jenkins home volume
while ! lsblk | grep sdf; do
  echo "Waiting for volume to attach..."
  sleep 5
done

DEVICE="/dev/nvme1n1"
if [ ! -b "$DEVICE" ]; then
  DEVICE="/dev/xvdf"
fi

# Check if volume is already formatted
if ! sudo blkid "$DEVICE"; then
  echo "Formatting volume..."
  mkfs -t ext4 "$DEVICE"
fi

# Mount the volume
mkdir -p /var/lib/jenkins
mount "$DEVICE" /var/lib/jenkins

# Add to fstab for persistent mount
DEVICE_UUID=$(blkid -s UUID -o value "$DEVICE")
echo "UUID=$DEVICE_UUID /var/lib/jenkins ext4 defaults,nofail 0 2" | tee -a /etc/fstab

# Set permissions
chown -R jenkins:jenkins /var/lib/jenkins
chmod 755 /var/lib/jenkins

# Configure Jenkins
sed -i 's/#JENKINS_JAVA_OPTIONS=/JENKINS_JAVA_OPTIONS="-Xmx1024m -Xms512m"/g' /etc/sysconfig/jenkins

# Start Jenkins
systemctl daemon-reload
systemctl start jenkins
systemctl enable jenkins

# Wait for Jenkins to start
echo "Waiting for Jenkins to start..."
for i in {1..60}; do
  if curl -f http://localhost:8080/login >/dev/null 2>&1; then
    echo "Jenkins started successfully"
    break
  fi
  echo "Attempt $i/60..."
  sleep 10
done

# Get and save initial admin password
ADMIN_PASSWORD=$(cat /var/lib/jenkins/secrets/initialAdminPassword)
echo "Jenkins Admin Password: $ADMIN_PASSWORD" > /tmp/jenkins_initial_admin_password.txt

# Install CloudWatch agent for monitoring
wget https://s3.amazonaws.com/amazoncloudwatch-agent/${aws_region}/amazon-cloudwatch-agent.rpm
rpm -U ./amazon-cloudwatch-agent.rpm

# Create CloudWatch config
cat > /opt/aws/amazon-cloudwatch-agent/etc/config.json << 'CWCONFIG'
{
  "logs": {
    "logs_collected": {
      "files": {
        "collect_list": [
          {
            "file_path": "/var/log/jenkins/jenkins.log",
            "log_group_name": "${log_group}",
            "log_stream_name": "jenkins-master"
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
          },
          "cpu_usage_iowait"
        ],
        "metrics_collection_interval": 300,
        "totalcpu": false
      },
      "disk": {
        "measurement": [
          {
            "name": "used_percent",
            "rename": "DISK_USED",
            "unit": "Percent"
          }
        ],
        "metrics_collection_interval": 300,
        "resources": [
          "/var/lib/jenkins"
        ]
      },
      "mem": {
        "measurement": [
          {
            "name": "mem_used_percent",
            "rename": "MEM_USED",
            "unit": "Percent"
          }
        ],
        "metrics_collection_interval": 300
      }
    }
  }
}
CWCONFIG

# Start CloudWatch agent
/opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
  -a fetch-config \
  -m ec2 \
  -s \
  -c file:/opt/aws/amazon-cloudwatch-agent/etc/config.json

# Setup daily backup to S3
cat > /usr/local/bin/backup-jenkins.sh << 'BACKUPSCRIPT'
#!/bin/bash
set -e

BACKUP_DATE=$(date +%Y-%m-%d-%H%M%S)
BACKUP_DIR="/tmp/jenkins-backup-$BACKUP_DATE"
S3_BUCKET="${s3_bucket}"
REGION="${region}"

echo "Starting Jenkins backup to S3..."

mkdir -p "$BACKUP_DIR"

# Stop Jenkins
systemctl stop jenkins

# Backup Jenkins home
tar czf "$BACKUP_DIR/jenkins-home-$BACKUP_DATE.tar.gz" \
  -C /var/lib/jenkins . \
  --exclude=workspace \
  --exclude=.m2

# Upload to S3
aws s3 cp "$BACKUP_DIR/jenkins-home-$BACKUP_DATE.tar.gz" \
  "s3://$S3_BUCKET/backups/jenkins-home/" \
  --region "$REGION"

# Cleanup local backup
rm -rf "$BACKUP_DIR"

# Start Jenkins
systemctl start jenkins

echo "Jenkins backup completed successfully"
BACKUPSCRIPT

chmod +x /usr/local/bin/backup-jenkins.sh

# Add cron job for daily backups
echo "0 2 * * * /usr/local/bin/backup-jenkins.sh" | crontab -

echo "====== Jenkins Master Initialization Completed ======"
echo "Initial Admin Password: $ADMIN_PASSWORD"
echo "Jenkins URL: http://localhost:8080"
