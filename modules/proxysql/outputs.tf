output "proxysql_instance_1_id" {
  description = "ProxySQL instance 1 ID"
  value       = aws_instance.proxysql_1.id
}

output "proxysql_instance_1_public_ip" {
  description = "ProxySQL instance 1 public IP"
  value       = aws_instance.proxysql_1.public_ip
}

output "proxysql_instance_1_private_ip" {
  description = "ProxySQL instance 1 private IP"
  value       = aws_instance.proxysql_1.private_ip
}

output "proxysql_instance_2_id" {
  description = "ProxySQL instance 2 ID"
  value       = var.ha_enabled ? aws_instance.proxysql_2[0].id : null
}

output "proxysql_instance_2_public_ip" {
  description = "ProxySQL instance 2 public IP"
  value       = var.ha_enabled ? aws_instance.proxysql_2[0].public_ip : null
}

output "proxysql_instance_2_private_ip" {
  description = "ProxySQL instance 2 private IP"
  value       = var.ha_enabled ? aws_instance.proxysql_2[0].private_ip : null
}

output "nlb_dns_name" {
  description = "Network Load Balancer DNS name"
  value       = var.create_nlb ? aws_lb.proxysql[0].dns_name : null
}

output "nlb_arn" {
  description = "Network Load Balancer ARN"
  value       = var.create_nlb ? aws_lb.proxysql[0].arn : null
}

output "security_group_id" {
  description = "Security group ID for ProxySQL"
  value       = aws_security_group.proxysql.id
}

output "mysql_endpoint" {
  description = "MySQL endpoint (NLB DNS if enabled, otherwise ProxySQL instance 1 IP)"
  value       = var.create_nlb ? aws_lb.proxysql[0].dns_name : aws_instance.proxysql_1.public_ip
}

output "admin_endpoint" {
  description = "ProxySQL admin endpoint"
  value       = "${aws_instance.proxysql_1.public_ip}:6032"
}