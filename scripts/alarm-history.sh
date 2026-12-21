#!/usr/bin/env bash
# Prints the recent state changes of all three alarms with timestamps.
# Run it from the project folder after an experiment and keep the output
# as evidence.
set -eu

REGION="${AWS_REGION:-us-east-1}"

for out in cpu_alarm_name status_check_alarm_name heartbeat_alarm_name; do
  name="$(terraform output -raw "$out")"
  echo "== $name"
  aws cloudwatch describe-alarm-history \
    --region "$REGION" \
    --alarm-name "$name" \
    --history-item-type StateUpdate \
    --max-items 15 \
    --query 'AlarmHistoryItems[].[Timestamp,HistorySummary]' \
    --output text
  echo
done