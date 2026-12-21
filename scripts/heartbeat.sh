#!/usr/bin/env bash
# Publishes the Heartbeat metric every 30 seconds until you press Ctrl+C.
# Usage:  ./scripts/heartbeat.sh 1    healthy, alarm stays OK
#         ./scripts/heartbeat.sh 0    unhealthy, alarm goes to ALARM
# Stop the script to make the data go missing.
set -u

VALUE="${1:-1}"
REGION="${AWS_REGION:-us-east-1}"

# Fail fast if this terminal has no working AWS login
if ! aws sts get-caller-identity --region "$REGION" > /dev/null 2>&1; then
  echo "AWS credentials are not working in this terminal. Nothing was published." >&2
  exit 1
fi

while true; do
  if aws cloudwatch put-metric-data \
    --region "$REGION" \
    --namespace AlarmStatesLab \
    --metric-name Heartbeat \
    --value "$VALUE"; then
    echo "$(date -u +%Y-%m-%dT%H:%M:%SZ) published Heartbeat=$VALUE"
  else
    echo "$(date -u +%Y-%m-%dT%H:%M:%SZ) FAILED to publish Heartbeat=$VALUE" >&2
  fi
  sleep 30
done