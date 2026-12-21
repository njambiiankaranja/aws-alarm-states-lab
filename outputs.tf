output "instance_id" {
  description = "ID of the test server"
  value       = aws_instance.web.id
}

output "public_ip" {
  description = "Public IP of the test server (nginx on port 80)"
  value       = aws_instance.web.public_ip
}

output "cpu_alarm_name" {
  value = aws_cloudwatch_metric_alarm.cpu.alarm_name
}

output "status_check_alarm_name" {
  value = aws_cloudwatch_metric_alarm.status_check.alarm_name
}

output "heartbeat_alarm_name" {
  value = aws_cloudwatch_metric_alarm.heartbeat.alarm_name
}