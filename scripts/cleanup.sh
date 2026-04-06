#!/bin/bash
set -e

# Jenkins Cleanup Script
# Removes old builds and artifacts to free up disk space

JENKINS_HOME="/var/lib/jenkins"
DAYS_TO_KEEP="${1:-30}"

echo "Starting Jenkins cleanup..."
echo "Keeping builds from last $DAYS_TO_KEEP days"
echo ""

# Find and delete old build artifacts
echo "Cleaning old build artifacts..."
find "$JENKINS_HOME/jobs" \
  -type f \
  -name "*.log" \
  -mtime +$DAYS_TO_KEEP \
  -delete

find "$JENKINS_HOME/jobs" \
  -type d \
  -name "builds" \
  -exec find {} -type d -mtime +$DAYS_TO_KEEP -exec rm -rf {} + \; 2>/dev/null || true

# Clean workspace
echo "Cleaning workspace..."
find "$JENKINS_HOME/workspace" \
  -type d \
  -mtime +$DAYS_TO_KEEP \
  -exec rm -rf {} + \; 2>/dev/null || true

# Clean cache
echo "Cleaning cache and temp files..."
find "$JENKINS_HOME" \
  -type f \
  -name "*.tmp" -o -name "*.bak" \
  -delete

# Cleanup old logs
echo "Cleaning old logs..."
find "$JENKINS_HOME/logs" \
  -type f \
  -mtime +$DAYS_TO_KEEP \
  -delete 2>/dev/null || true

echo ""
echo "Disk usage after cleanup:"
du -sh "$JENKINS_HOME"

echo ""
echo "✅ Jenkins cleanup completed!"
