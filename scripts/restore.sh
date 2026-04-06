#!/bin/bash
set -e

# Jenkins Restore Script
# Restores Jenkins from S3 backup

BACKUP_LOCATION="${1:-}"
RESTORE_DIR="/var/lib/jenkins"

if [ -z "$BACKUP_LOCATION" ]; then
    echo "Usage: $0 <s3://bucket/path/to/backup.tar.gz>"
    exit 1
fi

echo "Starting Jenkins restore from: $BACKUP_LOCATION"
echo ""

# Create temporary directory
TEMP_DIR=$(mktemp -d)
trap "rm -rf $TEMP_DIR" EXIT

# Download backup from S3
echo "Downloading backup from S3..."
aws s3 cp "$BACKUP_LOCATION" "$TEMP_DIR/jenkins-backup.tar.gz"

# Stop Jenkins
echo "Stopping Jenkins..."
systemctl stop jenkins
sleep 5

# Backup current Jenkins home (just in case)
echo "Creating safety backup of current Jenkins home..."
SAFETY_BACKUP="/tmp/jenkins-home-backup-$(date +%s).tar.gz"
tar czf "$SAFETY_BACKUP" \
  -C "$RESTORE_DIR" . \
  --exclude=workspace \
  2>/dev/null || true

echo "Safety backup created: $SAFETY_BACKUP"

# Restore backup
echo "Extracting backup..."
rm -rf "${RESTORE_DIR:?}"/*
tar xzf "$TEMP_DIR/jenkins-backup.tar.gz" -C "$RESTORE_DIR"

# Fix permissions
echo "Fixing permissions..."
chown -R jenkins:jenkins "$RESTORE_DIR"
chmod 755 "$RESTORE_DIR"

# Start Jenkins
echo "Starting Jenkins..."
systemctl start jenkins

# Wait for Jenkins to start
echo "Waiting for Jenkins to start..."
for i in {1..60}; do
    if curl -f http://localhost:8080/login >/dev/null 2>&1; then
        echo "✅ Jenkins started successfully"
        break
    fi
    if [ $i -eq 60 ]; then
        echo "❌ Jenkins failed to start"
        exit 1
    fi
    echo "Attempt $i/60..."
    sleep 10
done

echo ""
echo "✅ Jenkins restore completed successfully!"
echo "Safety backup: $SAFETY_BACKUP"
