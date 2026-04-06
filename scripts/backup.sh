#!/bin/bash
set -e

# Jenkins Backup Script
# Backs up Jenkins home directory to S3

BACKUP_DATE=$(date +%Y-%m-%d-%H%M%S)
BACKUP_DIR="/tmp/jenkins-backup-$BACKUP_DATE"
S3_BUCKET="${1:-}"
REGION="${2:-us-east-1}"
JENKINS_HOME="/var/lib/jenkins"

if [ -z "$S3_BUCKET" ]; then
    echo "Usage: $0 <s3-bucket> [region]"
    exit 1
fi

echo "Starting Jenkins backup..."
echo "Backup Date: $BACKUP_DATE"
echo "S3 Bucket: $S3_BUCKET"
echo "Region: $REGION"
echo ""

# Create backup directory
mkdir -p "$BACKUP_DIR"

# Stop Jenkins gracefully
echo "Stopping Jenkins..."
systemctl stop jenkins
sleep 5

# Backup Jenkins home
echo "Archiving Jenkins home..."
tar czf "$BACKUP_DIR/jenkins-home-$BACKUP_DATE.tar.gz" \
  -C "$JENKINS_HOME" . \
  --exclude=workspace \
  --exclude=.m2 \
  --exclude=.cache \
  2>&1 | tail -1

BACKUP_SIZE=$(du -sh "$BACKUP_DIR/jenkins-home-$BACKUP_DATE.tar.gz" | cut -f1)
echo "Backup size: $BACKUP_SIZE"

# Upload to S3
echo "Uploading to S3..."
aws s3 cp "$BACKUP_DIR/jenkins-home-$BACKUP_DATE.tar.gz" \
  "s3://$S3_BUCKET/backups/jenkins-home/$BACKUP_DATE/" \
  --region "$REGION" \
  --storage-class STANDARD_IA

# Backup Jenkins configuration
echo "Backing up Jenkins configuration..."
aws s3 cp "$JENKINS_HOME/jenkins.model.JenkinsLocationConfiguration.xml" \
  "s3://$S3_BUCKET/backups/config/$BACKUP_DATE/" \
  --region "$REGION"

aws s3 cp "$JENKINS_HOME/credentials.xml" \
  "s3://$S3_BUCKET/backups/config/$BACKUP_DATE/" \
  --region "$REGION" || true

# Start Jenkins
echo "Starting Jenkins..."
systemctl start jenkins

# Cleanup local backup
echo "Cleaning up..."
rm -rf "$BACKUP_DIR"

# Verify backup in S3
echo ""
echo "Verifying backup..."
aws s3 ls "s3://$S3_BUCKET/backups/jenkins-home/$BACKUP_DATE/" --region "$REGION"

echo ""
echo "✅ Jenkins backup completed successfully!"
echo "Backup location: s3://$S3_BUCKET/backups/jenkins-home/$BACKUP_DATE/"
