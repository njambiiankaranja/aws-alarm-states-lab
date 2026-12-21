resource "aws_sns_topic" "alerts" {
  name = "${var.project_name}-alerts"
}

resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

# Alarm 1: CPU on the server.
# 2 of the last 3 one-minute readings must be above the threshold, which
# shows the difference between evaluation_periods and datapoints_to_alarm.
resource "aws_cloudwatch_metric_alarm" "cpu" {
  alarm_name          = "${var.project_name}-cpu-high"
  alarm_description   = "Average CPU above ${var.cpu_threshold} percent for 2 of 3 minutes. Next step: open Session Manager, run top, find the busy process."
  namespace           = "AWS/EC2"
  metric_name         = "CPUUtilization"
  statistic           = "Average"
  comparison_operator = "GreaterThanThreshold"
  threshold           = var.cpu_threshold
  period              = 60
  evaluation_periods  = 3
  datapoints_to_alarm = 2
  treat_missing_data  = var.missing_data_behavior

  dimensions = {
    InstanceId = aws_instance.web.id
  }

  alarm_actions             = [aws_sns_topic.alerts.arn]
  ok_actions                = [aws_sns_topic.alerts.arn]
  insufficient_data_actions = [aws_sns_topic.alerts.arn]
}

# Alarm 2: EC2 status checks.
# A stopped instance stops publishing this metric, so what the alarm shows
# depends on treat_missing_data.
resource "aws_cloudwatch_metric_alarm" "status_check" {
  alarm_name          = "${var.project_name}-status-check-failed"
  alarm_description   = "EC2 status check failed, or the instance stopped reporting. Next step: check the instance state in the EC2 console, then its system log."
  namespace           = "AWS/EC2"
  metric_name         = "StatusCheckFailed"
  statistic           = "Maximum"
  comparison_operator = "GreaterThanThreshold"
  threshold           = 0
  period              = 60
  evaluation_periods  = 2
  treat_missing_data  = var.missing_data_behavior

  dimensions = {
    InstanceId = aws_instance.web.id
  }

  alarm_actions             = [aws_sns_topic.alerts.arn]
  ok_actions                = [aws_sns_topic.alerts.arn]
  insufficient_data_actions = [aws_sns_topic.alerts.arn]
}

# Alarm 3: a heartbeat metric you publish yourself (scripts/heartbeat.sh).
# Value 1 keeps it OK, value 0 breaches it, and stopping the script
# makes the data go missing. No server is involved, so each state is
# easy to trigger on purpose.
resource "aws_cloudwatch_metric_alarm" "heartbeat" {
  alarm_name          = "${var.project_name}-heartbeat"
  alarm_description   = "Heartbeat below 1, or no heartbeat received. Next step: check whether the heartbeat sender is still running."
  namespace           = "AlarmStatesLab"
  metric_name         = "Heartbeat"
  statistic           = "Minimum"
  comparison_operator = "LessThanThreshold"
  threshold           = 1
  period              = 60
  evaluation_periods  = 2
  treat_missing_data  = var.missing_data_behavior

  alarm_actions             = [aws_sns_topic.alerts.arn]
  ok_actions                = [aws_sns_topic.alerts.arn]
  insufficient_data_actions = [aws_sns_topic.alerts.arn]
}